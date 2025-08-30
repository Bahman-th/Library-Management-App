
import 'main.dart';


import 'package:flutter/material.dart';
import 'database/db_helper.dart';
import 'dart:math';

class AdminPage extends StatefulWidget {
  const AdminPage({Key? key}) : super(key: key);

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  List<Map<String, dynamic>> _borrowedBooks = [];
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _writerController = TextEditingController();
  final TextEditingController _publisherController = TextEditingController();
  final TextEditingController _genreController = TextEditingController();
  final TextEditingController _versionController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _existingController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadBorrowedBooks();
  }

  Future<void> _loadBorrowedBooks() async {
    final books = await DBHelper.instance.getBorrowedBooksWithUsers();
    setState(() {
      _borrowedBooks = books;
    });
  }

  int _calculateFine(DateTime dueDate) {
    final now = DateTime.now();
    if (now.isAfter(dueDate)) {
      return Random().nextInt(20) + 1; // Random fine between 1-20
    }
    return 0;
  }

  Future<void> _addBook() async {
    final book = {
      'BookName': _nameController.text,
      'Writer': _writerController.text,
      'Publisher': _publisherController.text,
      'Genre': _genreController.text,
      'Version': _versionController.text,
      'PublishYear': int.tryParse(_yearController.text) ?? 0,
      'ExistingVersions': int.tryParse(_existingController.text) ?? 1,
      'Status': 'Available'
    };
    await DBHelper.instance.insertBook(book);
    _nameController.clear();
    _writerController.clear();
    _publisherController.clear();
    _genreController.clear();
    _versionController.clear();
    _yearController.clear();
    _existingController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Book added successfully')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const MyApp()),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Borrowed Books', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ..._borrowedBooks.map((b) {
              final borrowedDate = DateTime.parse(b['borrowed_date'] as String);
              final dueDate = DateTime.parse(b['due_date'] as String);
              final fine = _calculateFine(dueDate);
              return Card(
                child: ListTile(
                  title: Text('${b['BookName']}'),
                  subtitle: Text(
                      'User: ${b['firstName']} ${b['lastName']}\nBorrowed: ${borrowedDate.toLocal()} \nDue: ${dueDate.toLocal()}'),
                  trailing: Text(fine > 0 ? 'Fine: $fine' : ''),
                ),
              );
            }).toList(),
            const Divider(),
            const Text('Add New Book', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Book Name')),
            TextField(controller: _writerController, decoration: const InputDecoration(labelText: 'Writer')),
            TextField(controller: _publisherController, decoration: const InputDecoration(labelText: 'Publisher')),
            TextField(controller: _genreController, decoration: const InputDecoration(labelText: 'Genre')),
            TextField(controller: _versionController, decoration: const InputDecoration(labelText: 'Version')),
            TextField(controller: _yearController, decoration: const InputDecoration(labelText: 'Publish Year'), keyboardType: TextInputType.number),
            TextField(controller: _existingController, decoration: const InputDecoration(labelText: 'Existing Copies'), keyboardType: TextInputType.number),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: _addBook,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.yellow.shade200),
                child: const Text('Add Book'))
          ],
        ),
      ),
    );
  }
}