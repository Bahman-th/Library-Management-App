-- جدول Users (مطابق DBHelper)
CREATE TABLE Users (
    userId INTEGER PRIMARY KEY,
    username TEXT NOT NULL,
    firstName TEXT NOT NULL,
    lastName TEXT NOT NULL,
    memberType TEXT
);

-- جدول SpecialUsers (ارجاع به Users.userId)
CREATE TABLE SpecialUsers (
    ID INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL,
    FOREIGN KEY (user_id) REFERENCES Users(userId)
);

-- جدول Books (مطابق DBHelper)
CREATE TABLE Books (
    BookID INTEGER PRIMARY KEY AUTOINCREMENT,
    BookName TEXT NOT NULL,
    Writer TEXT,
    Translator TEXT,
    Publisher TEXT,
    Genre TEXT,
    Version TEXT,
    PublishYear INTEGER,
    ExistingVersions INTEGER,
    Status TEXT
);

-- جدول UserBorrowedBooks (امانت‌ها)
CREATE TABLE UserBorrowedBooks (
    ID INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL,
    book_id INTEGER NOT NULL,
    borrowed_date TEXT DEFAULT (datetime('now')),
    due_date TEXT NOT NULL,
    returned INTEGER DEFAULT 0,
    FOREIGN KEY (user_id) REFERENCES Users(userId),
    FOREIGN KEY (book_id) REFERENCES Books(BookID)
);

-- جدول SpecialUserReservedBooks (رزرو کاربران ویژه)
CREATE TABLE SpecialUserReservedBooks (
    ID INTEGER PRIMARY KEY AUTOINCREMENT,
    special_user_id INTEGER NOT NULL,
    book_id INTEGER NOT NULL,
    reserved_date TEXT DEFAULT (datetime('now')),
    FOREIGN KEY (special_user_id) REFERENCES Users(userId),
    FOREIGN KEY (book_id) REFERENCES Books(BookID)
);