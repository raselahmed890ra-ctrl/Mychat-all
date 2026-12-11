import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(); // Configure with FlutterFire before running.
  runApp(const SimpleChatApp());
}

class SimpleChatApp extends StatelessWidget {
  const SimpleChatApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Simple Chat',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF128C7E)),
          useMaterial3: true,
        ),
        home: const AuthGate(),
      );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.data == null) return const PhoneLoginScreen();
        return const ChatHomeScreen();
      },
    );
  }
}

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});
  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final phone = TextEditingController(text: '+880');
  final otp = TextEditingController();
  String? verificationId;
  bool waiting = false;
  String message = '';

  Future<void> sendCode() async {
    setState(() { waiting = true; message = ''; });
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone.text.trim(),
      verificationCompleted: (credential) async {
        await FirebaseAuth.instance.signInWithCredential(credential);
        await saveProfile();
      },
      verificationFailed: (error) {
        if (mounted) setState(() { waiting = false; message = error.message ?? 'OTP পাঠানো যায়নি'; });
      },
      codeSent: (id, token) {
        if (mounted) setState(() { verificationId = id; waiting = false; message = 'OTP পাঠানো হয়েছে'; });
      },
      codeAutoRetrievalTimeout: (id) {
        verificationId = id;
      },
    );
  }

  Future<void> verifyCode() async {
    if (verificationId == null) return;
    setState(() => waiting = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId!, smsCode: otp.text.trim());
      await FirebaseAuth.instance.signInWithCredential(credential);
      await saveProfile();
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() { waiting = false; message = e.message ?? 'OTP সঠিক নয়'; });
    }
  }

  Future<void> saveProfile() async {
    final user = FirebaseAuth.instance.currentUser!;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'phoneNumber': user.phoneNumber,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  void dispose() { phone.dispose(); otp.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Simple Chat')),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 32),
        const Text('মোবাইল নম্বর দিয়ে প্রবেশ করুন', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        TextField(controller: phone, keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'মোবাইল নম্বর', hintText: '+8801XXXXXXXXX')),
        if (verificationId != null) ...[
          const SizedBox(height: 12),
          TextField(controller: otp, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '৬ সংখ্যার OTP')),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: waiting ? null : (verificationId == null ? sendCode : verifyCode),
          child: Text(waiting ? 'অপেক্ষা করুন...' : (verificationId == null ? 'OTP পাঠান' : 'যাচাই করুন')),
        ),
        if (message.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ]),
    ),
  );
}

class ChatHomeScreen extends StatelessWidget {
  const ChatHomeScreen({super.key});

  Future<void> findUser(BuildContext context) async {
    final controller = TextEditingController();
    final number = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('মোবাইল নম্বর দিয়ে খুঁজুন'),
        content: TextField(controller: controller, keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: '+8801XXXXXXXXX')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('বাতিল')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('খুঁজুন')),
        ],
      ),
    );
    controller.dispose();
    if (number == null || number.isEmpty || !context.mounted) return;
    final me = FirebaseAuth.instance.currentUser!;
    final result = await FirebaseFirestore.instance.collection('users')
        .where('phoneNumber', isEqualTo: number).limit(1).get();
    if (!context.mounted) return;
    if (result.docs.isEmpty || result.docs.first.id == me.uid) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ব্যবহারকারী পাওয়া যায়নি')));
      return;
    }
    final other = result.docs.first;
    final ids = [me.uid, other.id]..sort();
    final chatId = ids.join('_');
    await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
      'members': ids,
      'lastMessage': '',
      'lastMessageAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (!context.mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatId: chatId, otherPhone: number)));
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Simple Chat'), actions: [
        IconButton(tooltip: 'লগআউট', onPressed: () => FirebaseAuth.instance.signOut(),
          icon: const Icon(Icons.logout)),
      ]),
      floatingActionButton: FloatingActionButton(
        onPressed: () => findUser(context), child: const Icon(Icons.person_add_alt_1)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('chats')
          .where('members', arrayContains: uid)
          .orderBy('lastMessageAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('চ্যাট লোড হয়নি। Firestore index ও rules পরীক্ষা করুন।'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final chats = snapshot.data!.docs;
          if (chats.isEmpty) return const Center(child: Text('এখনো কোনো চ্যাট নেই। + চাপ দিয়ে শুরু করুন।'));
          return ListView.builder(itemCount: chats.length, itemBuilder: (context, index) {
            final data = chats[index].data();
            final members = List<String>.from(data['members'] ?? []);
            final otherId = members.firstWhere((id) => id != uid, orElse: () => '');
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text('ব্যবহারকারী ${otherId.isEmpty ? '' : otherId.substring(0, 6)}'),
              subtitle: Text(data['lastMessage'] ?? ''),
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => ChatScreen(chatId: chats[index].id, otherPhone: 'চ্যাট'))),
            );
          });
        },
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherPhone;
  const ChatScreen({super.key, required this.chatId, required this.otherPhone});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final message = TextEditingController();

  Future<void> send() async {
    final text = message.text.trim();
    if (text.isEmpty) return;
    message.clear();
    final db = FirebaseFirestore.instance;
    final chat = db.collection('chats').doc(widget.chatId);
    await chat.collection('messages').add({
      'text': text,
      'senderId': FirebaseAuth.instance.currentUser!.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await chat.set({
      'lastMessage': text,
      'lastMessageAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  void dispose() { message.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.otherPhone)),
    body: Column(children: [
      Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('chats').doc(widget.chatId)
          .collection('messages').orderBy('createdAt').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          final uid = FirebaseAuth.instance.currentUser!.uid;
          return ListView.builder(padding: const EdgeInsets.all(12), itemCount: docs.length,
            itemBuilder: (context, i) {
              final data = docs[i].data();
              final mine = data['senderId'] == uid;
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 280),
                  decoration: BoxDecoration(
                    color: mine ? const Color(0xFFD9FDD3) : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(14)),
                  child: Text(data['text'] ?? ''),
                ),
              );
            });
        },
      )),
      SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Row(children: [
          Expanded(child: TextField(controller: message, textInputAction: TextInputAction.send,
            onSubmitted: (_) => send(), decoration: const InputDecoration(
              hintText: 'মেসেজ লিখুন...', border: OutlineInputBorder()))),
          IconButton(onPressed: send, icon: const Icon(Icons.send, color: Color(0xFF128C7E))),
        ]),
      )),
    ]),
  );
}
