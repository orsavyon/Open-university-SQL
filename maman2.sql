-- 1.
-- Supplies
CREATE TABLE Supplies (
    sid INT PRIMARY KEY,
    sname VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    quantity INT NOT NULL CHECK (quantity >= 0),
    location VARCHAR(255) NOT NULL,
    area VARCHAR(50) NOT NULL
);

-- Volunteer
CREATE TABLE Volunteer (
    vid INT PRIMARY KEY,
    vname VARCHAR(100) NOT NULL,
    phone VARCHAR(20) NOT NULL UNIQUE,
    skill VARCHAR(50) NOT NULL,
    area VARCHAR(50) NOT NULL
);

-- Shelter
CREATE TABLE Shelter (
    id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    address VARCHAR(255) NOT NULL,
    capacity INT NOT NULL CHECK (capacity > 0),
    occupancy INT NOT NULL,
    contact VARCHAR(100) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    CHECK (occupancy >= 0 AND occupancy <= capacity)
);

-- Request
CREATE TABLE Request (
    rid INT PRIMARY KEY,
    id INT NOT NULL, -- מזהה מקלט
    sid INT NOT NULL, -- מזהה מוצר
    quantity INT NOT NULL CHECK (quantity > 0),
    priority VARCHAR(20) NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('בהמתנה', 'סופקה', 'נכשלה')),
    rdate DATE NOT NULL,
    FOREIGN KEY (id) REFERENCES Shelter(id),
    FOREIGN KEY (sid) REFERENCES Supplies(sid)
);

-- Distribution
CREATE TABLE Distribution (
    rid INT PRIMARY KEY,
    id INT, -- מזהה המקלט
    vid INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    ddate DATE NOT NULL,
    notes TEXT,
    FOREIGN KEY (rid) REFERENCES Request(rid),
    FOREIGN KEY (id) REFERENCES Shelter(id),
    FOREIGN KEY (vid) REFERENCES Volunteer(vid)
    -- (הערה: נדרש אילוץ נוסף (טריגר) כדי לוודא ש-id זהה בין Distribution ל-Request, אך לא נדרש להוסיף אותו כאן במפורש).
);

-- 2.
CREATE OR REPLACE FUNCTION trigf1()
RETURNS TRIGGER AS $$
DECLARE
    request_data RECORD;
    current_distributed_sum INT;
    new_total_distributed INT;
BEGIN
    -- שליפת הנתונים הנוכחיים של הבקשה (Request)
    SELECT
        quantity,
        status
    INTO
        request_data
    FROM
        Request
    WHERE
        rid = NEW.rid;

    -- אם לא נמצאה בקשה, מחזירים שגיאה (אילוץ זר אמור לטפל בזה, אבל מוסיף הגנה)
    IF NOT FOUND THEN
        RAISE EXCEPTION 'שגיאה: בקשת אספקה עם ID % אינה קיימת.', NEW.rid;
    END IF;

    -- בדיקה: האם הבקשה כבר סופקה?
    IF request_data.status = 'סופקה' OR request_data.status = 'done' THEN
        -- אם סופקה, מחזירים שגיאה ומונעים את ההכנסה.
        RAISE EXCEPTION 'שגיאה: הבקשה (ID: %) כבר סופקה. לא ניתן להוסיף רשומת הפצה נוספת.', NEW.rid;
        RETURN NULL; -- מונע את ההכנסה לטבלת Distribution
    END IF;

    -- חישוב סך הכמות שסופקה:
    -- חישוב הסכום הקיים בטבלת Distribution.
    SELECT COALESCE(SUM(quantity), 0)
    INTO current_distributed_sum
    FROM Distribution
    WHERE rid = NEW.rid;

    -- הוספת הכמות החדשה שאושרה כעת (NEW.quantity) לסך הכמות שסופקה
    new_total_distributed := current_distributed_sum + NEW.quantity;

    -- בדיקה ועדכון סטטוס (אם הושגה השלמה):
    IF new_total_distributed >= request_data.quantity THEN
        -- עדכון סטטוס הבקשה ל'סופקה'
        UPDATE Request
        SET status = 'סופקה'
        WHERE rid = NEW.rid;
    END IF;

    -- המשך הפעולה: מחזירים NEW כדי שהרשומה תיכנס לטבלה (Distribution).
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- הגדרת ההדק (הטריגר):
-- טריגר BEFORE INSERT יפעיל את הפונקציה trigf1 לפני כל הוספה ל-Distribution.
CREATE OR REPLACE TRIGGER tr_distribution_single_function
BEFORE INSERT ON Distribution
FOR EACH ROW
EXECUTE FUNCTION trigf1();

-- 3.
INSERT INTO Supplies (sid, sname, category, quantity, location, area) VALUES
(2, 'painkillers', 'medicine', 150, 'jerusalem depot', 'jerusalem'),
(4, 'energy bar', 'food', 120, 'tel aviv warehouse', 'central'),
(3, 'winter blanket', 'clothing', 215, 'haifa storage', 'north'),
(5, 'vitamins', 'medicine', 60, 'haifa storage', 'north'),
(6, 'raincoat', 'clothing', 25, 'beersheba storage', 'south'),
(1, 'mineral water', 'food', 95, 'tel aviv warehouse', 'central');

INSERT INTO Volunteer (vid, vname, phone, skill, area) VALUES
(1, 'ruth cohen', '1111234567', 'first aid', 'north'),
(2, 'danny levi', '1117654321', 'organizing', 'central'),
(3, 'michal peretz', '2229876543', 'transport', 'jerusalem'),
(4, 'yossi elkayam', '2225555555', 'first aid', 'south'),
(5, 'naama sharon', '3333333333', 'organizing', 'north');

INSERT INTO Shelter (id, name, address, capacity, occupancy, contact, phone) VALUES
(1, 'tel aviv shelter 1', 'herzl 10, tel aviv', 250, 100, 'ayelet levi', '555555'),
(2, 'jerusalem shelter 1', 'king david 20, jerusalem', 300, 150, 'menny cohen', '666666'),
(3, 'haifa shelter 1', 'hanassi 30, haifa', 200, 90, 'sarah israeli', '888888'),
(4, 'beersheba shelter 1', 'ben gurion 5, beersheba', 180, 70, 'ron ohana', '446666'),
(5, 'ashdod shelter 1', 'hagana 15, ashdod', 350, 180, 'shlomit levi', '118888');

INSERT INTO Request (rid, id, sid, quantity, priority, status, rdate) VALUES
(1, 1, 1, 50, 3, 'בהמתנה', '2025-06-20'),
(2, 2, 2, 40, 2, 'סופקה', '2025-06-21'),
(3, 3, 3, 60, 1, 'בהמתנה', '2025-06-22'),
(4, 3, 4, 30, 4, 'סופקה', '2025-06-23'),
(5, 3, 2, 25, 2, 'בהמתנה', '2025-06-24'),
(6, 5, 4, 20, 2, 'בהמתנה', '2025-06-25'),
(7, 5, 6, 15, 1, 'בהמתנה', '2025-06-25'),
(8, 3, 2, 35, 3, 'סופקה', '2025-06-26'),
(9, 1, 5, 45, 2, 'בהמתנה', '2025-06-26'),
(10, 3, 4, 55, 1, 'בהמתנה', '2025-06-27');

INSERT INTO Distribution (rid, id, vid, quantity, ddate, notes) VALUES
(1, 1, 2, 50, '2025-06-25', 'delivered on time'),
(3, 3, 1, 60, '2025-06-26', 'fully delivered'),
(5, 2, 2, 25, '2025-06-27', 'delivered on time'),
(6, 4, 5, 20, '2025-06-27', 'delivered on time'),
(7, 5, 1, 35, '2025-06-28', 'fully delivered'),
(9, 5, 3, 55, '2025-06-28', 'fully delivered');

-- 4.
SELECT
    id,
    name,
    capacity
FROM
    Shelter
WHERE
    capacity > 200;

-- 5.
SELECT DISTINCT
    T1.vname
FROM
    Volunteer AS T1
JOIN
    Distribution AS T2 ON T1.vid = T2.vid
JOIN
    Request AS T3 ON T2.rid = T3.rid
JOIN
    Supplies AS T4 ON T3.sid = T4.sid
WHERE
    T4.category = 'clothing';

-- 6.
SELECT
    T1.vid,
    T2.vname
FROM
    Distribution AS T1
JOIN
    Volunteer AS T2 ON T1.vid = T2.vid
GROUP BY
    T1.vid, T2.vname
HAVING
    COUNT(DISTINCT T1.id) > 50;

-- 7.
SELECT
    id,
    name,
    contact
FROM
    Shelter
WHERE
    occupancy > (
        SELECT
            AVG(capacity) / 2
        FROM
            Shelter
    );

-- 8.
WITH AvgQuantityPerSupply AS (
    -- 1. מחשבת את הכמות הממוצעת שביקשו עבור כל מוצר
    SELECT
        sid,
        AVG(quantity) AS avg_qty
    FROM
        Request
    GROUP BY
        sid
)
SELECT
    T1.vid,
    T1.vname
FROM
    Volunteer AS T1
WHERE
    T1.vid NOT IN (
        -- 2. מציאת ה-VID של כל המתנדבים שהפיצו בקשה "גדולה"
        SELECT
            T3.vid
        FROM
            Request AS T2
        JOIN
            Distribution AS T3 ON T2.rid = T3.rid
        JOIN
            AvgQuantityPerSupply AS T4 ON T2.sid = T4.sid
        WHERE
            -- התנאי: כמות הבקשה (T2.quantity) גבוהה מהממוצע למוצר זה (T4.avg_qty)
            T2.quantity > T4.avg_qty
    );

-- 9.
SELECT
    T1.vid,
    T1.vname
FROM
    Volunteer AS T1
JOIN
    Distribution AS T2 ON T1.vid = T2.vid
WHERE
    T1.skill = 'organizing' -- מסננים רק מתנדבים שמתמחים בארגון
GROUP BY
    T1.vid, T1.vname
ORDER BY
    SUM(T2.quantity) DESC -- מסדרים מהכמות הגדולה ביותר
LIMIT 1; -- בוחרים רק את המתנדב הראשון (בעל הסכום הגבוה ביותר)

-- 10.
SELECT
    T1.id,
    T1.name,
    T1.address
FROM
    Shelter AS T1
JOIN
    Request AS T2 ON T1.id = T2.id
JOIN
    Supplies AS T3 ON T2.sid = T3.sid
WHERE
    -- 1. תנאי הסינון הראשוני: המקלט לא נמצא בקבוצת המקלטים ה"בעייתיים"
    T1.id NOT IN (
        SELECT
            R.id
        FROM
            Request AS R
        JOIN
            Supplies AS S ON R.sid = S.sid
        WHERE
            S.sname = 'winter blanket'
            AND R.quantity < 50
    )
    -- 2. התמקדות בבקשות למים מינרליים בלבד
    AND T3.sname = 'mineral water'
GROUP BY
    T1.id, T1.name, T1.address
ORDER BY
    SUM(T2.quantity) DESC -- 3. סידור לפי סך הכמות הכוללת של מים מינרליים
LIMIT 1; -- 4. בחירת המקלט בעל הסכום הגבוה ביותר