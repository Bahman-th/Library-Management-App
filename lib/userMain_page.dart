import 'package:flutter/material.dart';
import 'database/db_helper.dart';
import 'BookDetail_page.dart';
import 'main.dart';

class UserMainPage extends StatefulWidget {
  final int userId; // تغییر از String به int
  const UserMainPage({super.key, required this.userId});

  @override
  State<UserMainPage> createState() => _UserMainPageState();
}

class _UserMainPageState extends State<UserMainPage> {
  List<Map<String, dynamic>> _books = [];
  List<Map<String, dynamic>> _filteredBooks = [];
  final TextEditingController _searchController = TextEditingController();
  bool? _isSpecialUser;
  Set<int> _borrowedBooks = {};

  @override
  void initState() {
    super.initState();
    _loadBooks();
    _checkIfSpecialUser();
    _loadBorrowedBooks();
  }

  Future<void> _checkIfSpecialUser() async {
    final db = await DBHelper.instance.database;
    try {
      final result = await db.query(
        'SpecialUsers',
        where: 'user_id = ?',
        whereArgs: [widget.userId],
        limit: 1,
      );
      setState(() {
        _isSpecialUser = result.isNotEmpty;
      });
      debugPrint("Special user check for ${widget.userId}: ${result.isNotEmpty}");
    } catch (e) {
      debugPrint("Error checking special user: $e");
      setState(() {
        _isSpecialUser = false;
      });
    }
  }

  Future<void> _loadBooks() async {
    try {
      final db = await DBHelper.instance.database;
      final result = await db.query('Books');
      debugPrint("Loaded books count: ${result.length}");
      setState(() {
        _books = result;
        _filteredBooks = List.from(_books);
      });
    } catch (e) {
      debugPrint("Error loading books: $e");
      setState(() {
        _books = [];
        _filteredBooks = [];
      });
    }
  }

  Future<void> _loadBorrowedBooks() async {
    try {
      final borrowed = await DBHelper.instance.getBorrowedBooks(widget.userId);
      setState(() {
        _borrowedBooks = borrowed.toSet();
      });
    } catch (e) {
      debugPrint("Error loading borrowed books: $e");
      setState(() {
        _borrowedBooks = {};
      });
    }
  }

  void _searchBooks(String query) {
    final filtered = _books.where((book) {
      final name = book['BookName']?.toString().toLowerCase() ?? '';
      return name.contains(query.toLowerCase());
    }).toList();

    setState(() {
      _filteredBooks = filtered;
    });
  }

  Future<void> _borrowBook(int bookId) async {
    final bookIndex = _filteredBooks.indexWhere((b) => b['BookID'] == bookId);
    if (bookIndex == -1) return;

    final currentExisting = _filteredBooks[bookIndex]['ExistingVersions'] ?? 0;
    if (currentExisting <= 0) return;

    setState(() {
      final updatedBook = Map<String, dynamic>.from(_filteredBooks[bookIndex]);
      updatedBook['ExistingVersions'] = currentExisting - 1;
      _filteredBooks[bookIndex] = updatedBook;
      _borrowedBooks.add(bookId);
    });

    try {
      await DBHelper.instance.borrowBook(widget.userId, bookId);
    } catch (e) {
      debugPrint("Error borrowing book: $e");
      setState(() {
        final revertedBook = Map<String, dynamic>.from(_filteredBooks[bookIndex]);
        revertedBook['ExistingVersions'] = currentExisting;
        _filteredBooks[bookIndex] = revertedBook;
        _borrowedBooks.remove(bookId);
      });
    }
  }

  Future<void> _returnBook(int bookId) async {
    final bookIndex = _filteredBooks.indexWhere((b) => b['BookID'] == bookId);
    if (bookIndex == -1) return;

    final currentExisting = _filteredBooks[bookIndex]['ExistingVersions'] ?? 0;

    setState(() {
      final updatedBook = Map<String, dynamic>.from(_filteredBooks[bookIndex]);
      updatedBook['ExistingVersions'] = currentExisting + 1;
      _filteredBooks[bookIndex] = updatedBook;
      _borrowedBooks.remove(bookId);
    });

    try {
      await DBHelper.instance.removeBorrowedBook(widget.userId, bookId);
    } catch (e) {
      debugPrint("Error returning book: $e");
      setState(() {
        final revertedBook = Map<String, dynamic>.from(_filteredBooks[bookIndex]);
        revertedBook['ExistingVersions'] = currentExisting;
        _filteredBooks[bookIndex] = revertedBook;
        _borrowedBooks.add(bookId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('کتاب‌ها'),
        backgroundColor: Colors.yellow.shade200,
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'جستجوی کتاب',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => _searchBooks(_searchController.text),
                ),
              ),
              onChanged: _searchBooks,
            ),
          ),
          Expanded(
            child: _filteredBooks.isEmpty
                ? const Center(child: Text('کتابی موجود نیست'))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    itemCount: _filteredBooks.length,
                    itemBuilder: (context, index) {
                      final book = _filteredBooks[index];
                      final bookId = book['BookID'] as int;
                      final name = book['BookName'] ?? '';
                      final writer = book['Writer'] ?? '';
                      final publisher = book['Publisher'] ?? '';
                      final genre = book['Genre'] ?? '';
                      final version = book['Version'] ?? '';
                      final publishYear = book['PublishYear'] ?? '';
                      final existing = book['ExistingVersions'] ?? 0;
                      final isBorrowed = _borrowedBooks.contains(bookId);

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text('نویسنده: $writer', style: const TextStyle(fontSize: 16)),
                              Text('ناشر: $publisher', style: const TextStyle(fontSize: 16)),
                              Text('ژانر: $genre', style: const TextStyle(fontSize: 16)),
                              Text('نسخه: $version', style: const TextStyle(fontSize: 16)),
                              Text('سال انتشار: $publishYear', style: const TextStyle(fontSize: 16)),
                              Text('موجودی: $existing', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  ElevatedButton(
                                    onPressed: (existing > 0 && !isBorrowed) ? () => _borrowBook(bookId) : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('به امانت گرفتن'),
                                  ),
                                  const SizedBox(width: 12),
                                  ElevatedButton(
                                    onPressed: isBorrowed ? () => _returnBook(bookId) : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('تحویل کتاب'),
                                  ),
                                  const SizedBox(width: 12),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => BookDetailPage(
                                            bookId: bookId,
                                            userId: widget.userId,
                                            isSpecialUser: _isSpecialUser ?? false,
                                          ),
                                        ),
                                      );
                                    },
                                    child: const Text('جزئیات'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}