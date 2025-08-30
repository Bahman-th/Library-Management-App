import 'package:flutter/material.dart';
import 'dart:async';
import 'database/db_helper.dart';
import 'main.dart';

class BookDetailPage extends StatefulWidget {
  final int bookId;
  final int userId;
  final bool isSpecialUser;

  const BookDetailPage({
    super.key,
    required this.bookId,
    required this.userId,
    required this.isSpecialUser,
  });

  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  Map<String, dynamic>? _book;
  bool _userHasBorrowed = false;
  bool _isReservedSpecial = false;
  bool _isReturning = false;
  String? _returnMessage;

  DateTime? _borrowEndTime;
  Timer? _timer;
  int _remainingSeconds = 0;

  bool _isDarkTheme = false;

  @override
  void initState() {
    super.initState();
    _loadBook();
    _checkBorrowStatus();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadBook() async {
    final db = await DBHelper.instance.database;
    final result = await db.query(
      'Books',
      where: 'BookID = ?',
      whereArgs: [widget.bookId],
      limit: 1,
    );
    if (result.isNotEmpty) {
      setState(() {
        _book = result.first;
      });
    }
  }

  Future<void> _checkBorrowStatus() async {
    final borrowed = await DBHelper.instance.isBookBorrowedByUser(widget.userId, widget.bookId);
    final reserved = widget.isSpecialUser
        ? await DBHelper.instance.isBookReservedBySpecialUser(widget.userId, widget.bookId)
        : false;

    // Load borrow end time from UserBorrowedBooks if borrowed
    DateTime? borrowEnd;
    if (borrowed) {
      final db = await DBHelper.instance.database;
      final result = await db.query(
        'UserBorrowedBooks',
        where: 'user_id = ? AND book_id = ? AND returned = 0',
        whereArgs: [widget.userId, widget.bookId],
        limit: 1,
      );
      if (result.isNotEmpty) {
        final borrowedDate = DateTime.parse(result.first['borrowed_date'] as String);
        borrowEnd = borrowedDate.add(const Duration(minutes: 5));
      }
    }

    setState(() {
      _userHasBorrowed = borrowed;
      _isReservedSpecial = reserved;
      _borrowEndTime = borrowEnd;
      _isReturning = false;
    });

    if (_borrowEndTime != null) _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _updateRemainingSeconds();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final now = DateTime.now();
      final diff = _borrowEndTime!.difference(now);
      if (diff.isNegative) {
        _timer?.cancel();
        setState(() {
          _remainingSeconds = 0;
          _userHasBorrowed = false;
          _isReturning = false;
        });
      } else {
        setState(() {
          _remainingSeconds = diff.inSeconds;
        });
      }
    });
  }

  void _updateRemainingSeconds() {
    if (_borrowEndTime == null) {
      setState(() {
        _remainingSeconds = 0;
      });
      _timer?.cancel();
      return;
    }
    final now = DateTime.now();
    final diff = _borrowEndTime!.difference(now);
    if (diff.isNegative) {
      _timer?.cancel();
      setState(() {
        _remainingSeconds = 0;
        _userHasBorrowed = false;
        _isReturning = false;
      });
    } else {
      setState(() {
        _remainingSeconds = diff.inSeconds;
      });
    }
  }

  Future<void> _borrowBook() async {
    if (_book == null) return;

    // Disable the button and decrease the local count immediately
    setState(() {
      _userHasBorrowed = true;
      _returnMessage = null;
      _borrowEndTime = DateTime.now().add(const Duration(minutes: 5));
      _book!['ExistingVersions'] = ((_book!['ExistingVersions'] as int?) ?? 1) - 1;
      _isReturning = false;
      _isReservedSpecial = false; // disable reserve button after borrow
    });

    // Update the database
    await DBHelper.instance.borrowBook(widget.userId, widget.bookId);
    await DBHelper.instance.decreaseBookStock(widget.bookId);

    // Reload the book from database to ensure UI is in sync
    await _loadBook();

    // Start the timer
    _startTimer();
  }

  Future<void> _returnBook() async {
    if (_book == null || _isReturning) return;

    _timer?.cancel(); // stop the countdown immediately

    final now = DateTime.now();
    final isOnTime = _borrowEndTime != null && now.isBefore(_borrowEndTime!);

    setState(() {
      _userHasBorrowed = false;
      _book!['ExistingVersions'] = (_book!['ExistingVersions'] ?? 0) + 1;
      _returnMessage = isOnTime ? 'کتاب در موعد مقرر تحویل داده شد' : 'تحویل کتاب مشمول جریمه دیرکرد شد';
      _borrowEndTime = null;
      _remainingSeconds = 0;
      _isReturning = true; // disables the return button
    });

    await DBHelper.instance.returnBook(widget.userId, widget.bookId);
    await DBHelper.instance.increaseBookStock(widget.bookId);
    await DBHelper.instance.removeBorrowedBook(widget.userId, widget.bookId);

    // Reload the book to sync UI with DB
    await _loadBook();
  }

  Future<void> _reserveBook() async {
    if (_book == null) return;
    if (widget.isSpecialUser) {
      await DBHelper.instance.reserveBook(widget.userId, widget.bookId);
      setState(() {
        _isReservedSpecial = true;
      });
    }
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final themeData = _isDarkTheme ? ThemeData.dark() : ThemeData.light();

    if (_book == null) {
      return Theme(
        data: themeData,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('جزییات کتاب'),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: () {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MyApp()));
                },
              ),
              IconButton(
                icon: Icon(_isDarkTheme ? Icons.dark_mode : Icons.light_mode),
                onPressed: () {
                  setState(() {
                    _isDarkTheme = !_isDarkTheme;
                  });
                },
              ),
            ],
          ),
          body: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final name = _book!['BookName'] ?? '';
    final writer = _book!['Writer'] ?? '';
    final genre = _book!['Genre'] ?? '';
    final publisher = _book!['Publisher'] ?? '';
    final existing = (_book!['ExistingVersions'] as int?) ?? 0;

    return Theme(
      data: themeData,
      child: Scaffold(
        appBar: AppBar(
          title: Text(name),
          backgroundColor: Colors.yellow.shade200,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MyApp()));
              },
            ),
            IconButton(
              icon: Icon(_isDarkTheme ? Icons.dark_mode : Icons.light_mode),
              onPressed: () {
                setState(() {
                  _isDarkTheme = !_isDarkTheme;
                });
              },
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('نام کتاب: $name', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('نویسنده: $writer', style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 4),
              Text('ژانر: $genre', style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 4),
              Text('ناشر: $publisher', style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 8),
              Text('موجودی: $existing', style: const TextStyle(fontSize: 16)),
              if (_userHasBorrowed && _remainingSeconds > 0) ...[
                const SizedBox(height: 8),
                Text('زمان باقی‌مانده: ${_formatDuration(_remainingSeconds)}', style: const TextStyle(fontSize: 16, color: Colors.red)),
              ] else if (!_userHasBorrowed && _returnMessage != null) ...[
                const SizedBox(height: 8),
                Text(_returnMessage!, style: const TextStyle(fontSize: 16, color: Colors.blue)),
              ],
              const Spacer(),
              Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.yellow.shade200),
                      onPressed: (!_userHasBorrowed && (_book!['ExistingVersions'] as int?)! > 0) ? _borrowBook : null,
                      child: const Text('به امانت گرفتن'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: (_userHasBorrowed && !_isReturning) ? _returnBook : null,
                      child: const Text('تحویل کتاب'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (widget.isSpecialUser && existing <= 0 && !_userHasBorrowed)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isReservedSpecial ? null : _reserveBook,
                        child: const Text('رزرو کتاب'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}