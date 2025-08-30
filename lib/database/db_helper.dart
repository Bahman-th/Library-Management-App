import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DBHelper {
  DBHelper._internal();
  static final DBHelper instance = DBHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'library.db');

    await deleteDatabase(path);

    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        String sql = await rootBundle.loadString('assets/uu.sql');
        List<String> statements = sql.split(';');
        for (var stmt in statements) {
          if (stmt.trim().isNotEmpty) {
            await db.execute(stmt);
          }
        }
      },
    );

    await _insertInitialData(db);

    return db;
  }

  Future<void> _insertInitialData(Database db) async {
    // جدول Users
    await db.delete('Users');
    await db.delete('SpecialUsers');
    await db.delete('Books');
    await db.delete('UserBorrowedBooks');
    await db.delete('SpecialUserReservedBooks');

    // کاربران عادی
    List<Map<String, dynamic>> ordinaryUsers = [
      {'userId': 1001, 'username': 'maryam', 'firstName': 'Maryam', 'lastName': 'Ahmadi', 'memberType': 'Ordinary'},
      {'userId': 1002, 'username': 'reza', 'firstName': 'Reza', 'lastName': 'Jafari', 'memberType': 'Ordinary'},
      {'userId': 1003, 'username': 'niloofar', 'firstName': 'Niloofar', 'lastName': 'Shahbazi', 'memberType': 'Ordinary'},
      {'userId': 1004, 'username': 'mohammad', 'firstName': 'Mohammad', 'lastName': 'Ebrahimi', 'memberType': 'Ordinary'},
      {'userId': 1005, 'username': 'fatemeh', 'firstName': 'Fatemeh', 'lastName': 'Nikzad', 'memberType': 'Ordinary'},
    ];
    for (var u in ordinaryUsers) await db.insert('Users', u);

    // کاربران ویژه
    List<Map<String, dynamic>> specialUsers = [
      {'userId': 2001, 'username': 'ali', 'firstName': 'Ali', 'lastName': 'Karimi', 'memberType': 'Special'},
      {'userId': 2002, 'username': 'sara', 'firstName': 'Sara', 'lastName': 'Moradi', 'memberType': 'Special'},
      {'userId': 2003, 'username': 'hossein', 'firstName': 'Hossein', 'lastName': 'Rahimi', 'memberType': 'Special'},
    ];
    for (var u in specialUsers) {
      await db.insert('Users', u);
      await db.insert('SpecialUsers', {'user_id': u['userId']});
    }

    // کتاب‌ها
    List<Map<String, dynamic>> books = [
      {'BookID': 1, 'BookName': 'Database Systems', 'Publisher': 'Pearson', 'Genre': 'Education', 'ExistingVersions': 3, 'Writer': 'Elmasri'},
      {'BookID': 2, 'BookName': 'Artificial Intelligence', 'Publisher': 'MIT Press', 'Genre': 'Education', 'ExistingVersions': 2, 'Writer': 'Russell'},
      {'BookID': 3, 'BookName': 'Clean Code', 'Publisher': 'Prentice Hall', 'Genre': 'Programming', 'ExistingVersions': 1, 'Writer': 'Robert Martin'},
      {'BookID': 4, 'BookName': 'The Alchemist', 'Publisher': 'HarperCollins', 'Genre': 'Novel', 'ExistingVersions': 4, 'Writer': 'Paulo Coelho'},
      {'BookID': 5, 'BookName': 'Psychology 101', 'Publisher': 'Oxford', 'Genre': 'Psychology', 'ExistingVersions': 2, 'Writer': 'John Smith'},
      {'BookID': 6, 'BookName': 'Modern Physics', 'Publisher': 'McGraw-Hill', 'Genre': 'Science', 'ExistingVersions': 3, 'Writer': 'Serway'},
    ];
    for (var b in books) await db.insert('Books', b);

    // Borrow نمونه
    await db.insert('UserBorrowedBooks', {
      'user_id': 1001,
      'book_id': 3,
      'borrowed_date': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
      'due_date': DateTime.now().add(const Duration(days: 6)).toIso8601String(),
      'returned': 0
    });
    await db.insert('UserBorrowedBooks', {
      'user_id': 2001,
      'book_id': 1,
      'borrowed_date': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
      'due_date': DateTime.now().add(const Duration(days: 5)).toIso8601String(),
      'returned': 0
    });

    // رزرو کاربران ویژه
    await db.insert('SpecialUserReservedBooks', {
      'special_user_id': 2002,
      'book_id': 2,
      'reserved_date': DateTime.now().toIso8601String()
    });
  }

  Future<List<Map<String, dynamic>>> getAll(String table) async {
    final db = await database;
    return await db.query(table);
  }

  Future<bool> isBookBorrowedByUser(int userId, int bookId) async {
    final db = await database;
    final result = await db.query(
      'UserBorrowedBooks',
      where: 'user_id = ? AND book_id = ? AND returned = 0',
      whereArgs: [userId, bookId],
    );
    return result.isNotEmpty;
  }

  Future<bool> isBookReservedBySpecialUser(int specialUserId, int bookId) async {
    final db = await database;
    final result = await db.query(
      'SpecialUserReservedBooks',
      where: 'special_user_id = ? AND book_id = ?',
      whereArgs: [specialUserId, bookId],
    );
    return result.isNotEmpty;
  }

  Future<int> borrowBook(int userId, int bookId, {DateTime? dueDate}) async {
    final db = await database;
    final borrowedId = await db.insert('UserBorrowedBooks', {
      'user_id': userId,
      'book_id': bookId,
      'borrowed_date': DateTime.now().toIso8601String(),
      'due_date': (dueDate ?? DateTime.now().add(const Duration(days: 5))).toIso8601String(),
      'returned': 0,
    });
    await decreaseBookStock(bookId);
    return borrowedId;
  }

  Future<int> returnBook(int userId, int bookId) async {
    final db = await database;
    final result = await db.update(
      'UserBorrowedBooks',
      {'returned': 1},
      where: 'user_id = ? AND book_id = ?',
      whereArgs: [userId, bookId],
    );
    await increaseBookStock(bookId);
    return result;
  }

  Future<int> reserveBook(int specialUserId, int bookId) async {
    final db = await database;
    return await db.insert('SpecialUserReservedBooks', {
      'special_user_id': specialUserId,
      'book_id': bookId,
      'reserved_date': DateTime.now().toIso8601String(),
    });
  }

  Future<int> markReservedBookAsBorrowed(int specialUserId, int bookId) async {
    final db = await database;
    return await db.delete(
      'SpecialUserReservedBooks',
      where: 'special_user_id = ? AND book_id = ?',
      whereArgs: [specialUserId, bookId],
    );
  }

  Future<void> decreaseBookStock(int bookId) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE Books SET ExistingVersions = ExistingVersions - 1 WHERE BookID = ?',
      [bookId],
    );
  }

  Future<void> increaseBookStock(int bookId) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE Books SET ExistingVersions = ExistingVersions + 1 WHERE BookID = ?',
      [bookId],
    );
  }

  Future<int> removeBorrowedBook(int userId, int bookId) async {
    final db = await database;
    return await db.delete(
      'UserBorrowedBooks',
      where: 'user_id = ? AND book_id = ?',
      whereArgs: [userId, bookId],
    );
  }

  Future<int> removeReservedBook(int specialUserId, int bookId) async {
    final db = await database;
    return await db.delete(
      'SpecialUserReservedBooks',
      where: 'special_user_id = ? AND book_id = ?',
      whereArgs: [specialUserId, bookId],
    );
  }
  Future<List<int>> getBorrowedBooks(int userId) async {
  final db = await database;
  final result = await db.query(
    'UserBorrowedBooks',
    where: 'user_id = ? AND returned = 0',
    whereArgs: [userId],
  );
  return result.map<int>((row) => row['book_id'] as int).toList();
}

  Future<List<Map<String, dynamic>>> getBorrowedBooksWithUsers() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT ub.ID as borrowId, u.userId, u.firstName, u.lastName, b.BookID, b.BookName, ub.borrowed_date, ub.due_date
      FROM UserBorrowedBooks ub
      JOIN Users u ON ub.user_id = u.userId
      JOIN Books b ON ub.book_id = b.BookID
      WHERE ub.returned = 0
    ''');
  }

  Future<int> addFine(int borrowId, int delayedDays, double price, String handledBy) async {
    final db = await database;
    return await db.insert('Fine', {
      'BorrowID': borrowId,
      'DelayedDays': delayedDays,
      'Price': price,
      'PaymentStatus': 'Unpaid',
      'HandledBy': handledBy,
    });
  }

  Future<int> insertBook(Map<String, dynamic> book) async {
    final db = await database;
    return await db.insert('Books', book);
  }
}