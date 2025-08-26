-- יצירת מסד נתונים
CREATE DATABASE covid_19;
GO
USE covid_19;
GO

-- יצירת טבלאות
CREATE TABLE viruses (
    ID SMALLINT PRIMARY KEY,
    vName VARCHAR(20) NOT NULL UNIQUE,
    SHORT_DESC VARCHAR(50),
    ID_DATE DATE NOT NULL,
    MEDICINE_DATE DATE
);

CREATE TABLE medicines (
    ID SMALLINT PRIMARY KEY,
    mNAME VARCHAR(20) NOT NULL UNIQUE
);

CREATE TABLE TEST (
    GREM_ID SMALLINT FOREIGN KEY REFERENCES viruses(ID),
    MEDICIN_ID SMALLINT FOREIGN KEY REFERENCES medicines(ID),
    TEST_DATE DATE,
    REACTION_TYPE VARCHAR(10) CHECK (REACTION_TYPE IN ('dead', 'dying', 'alive')),
    CONSTRAINT pk PRIMARY KEY (GREM_ID, MEDICIN_ID)
);

CREATE TABLE archive (
    GERM_NAME VARCHAR(20),
    GERM_ID_A SMALLINT,
    TEST_DATE DATE,
    MEDICINE_NAME VARCHAR(20),
    REACTION_TYPE VARCHAR(10)
);

CREATE TABLE errorMessage (
    message VARCHAR(300)
);

--שאלה 1-יצירת VIEW
CREATE VIEW VACCINE_VIEW AS
SELECT 
    m.mNAME AS VaccineName,        -- שם התרופה
    v.vName AS GermName,           -- שם החיידק
    v.MEDICINE_DATE AS VaccineDate -- תאריך מציאת התרופה (החיסון)
FROM 
	viruses v JOIN TEST t ON v.ID = t.GREM_ID
JOIN 
    medicines m ON t.MEDICIN_ID = m.ID
WHERE  t.REACTION_TYPE = 'dead'; -- חיסון שהביא למות החיידק

--הרצה
--SELECT * FROM VACCINE_VIEW;


--שאלה 2- יצירת פרוצדורה COPY_TO_ARCHIVE 
CREATE PROCEDURE COPY_TO_ARCHIVE
--מזהה החיידק
    @code_germ INT
AS
BEGIN
--העתקת כל הניסויים לפי המזהה לטבלת ארכיון 
    INSERT INTO archive (GERM_NAME, GERM_ID_A, TEST_DATE, MEDICINE_NAME, REACTION_TYPE)
    SELECT 
        v.vName,
        t.GREM_ID,
        t.TEST_DATE,
        m.mNAME,
        t.REACTION_TYPE
    FROM TEST t
    JOIN viruses v ON v.ID = t.GREM_ID
    JOIN medicines m ON m.ID = t.MEDICIN_ID
    WHERE t.GREM_ID = @code_germ;

	--מחיקת האיברים אחרי שנגמרה ההעתקה
    DELETE FROM TEST
    WHERE GREM_ID = @code_germ;
END;

EXEC COPY_TO_ARCHIVE @code_germ = 1;

-- ADD_TEST_SQL שאלה 3- יצירת פרוצדורה
-- יצירת או עדכון פרוצדורה להוספת ניסוי
create PROCEDURE ADD_TEST_SQL 
    @vName VARCHAR(20), 
    @mNAME VARCHAR(20), 
    @TEST_DATE DATE, 
    @REACTION_TYPE VARCHAR(10)
AS
BEGIN
    -- בדיקה האם סטטוס הניסוי תקין
    IF @REACTION_TYPE IN ('dead', 'dying', 'alive')
    BEGIN
        -- משתנים לאחסון מזהי החיידק והתרופה
        DECLARE @GREM_ID INT = NULL;
        DECLARE @MED_ID INT = NULL;

        -- שליפת מזהי החיידק והתרופה
        SELECT @GREM_ID = ID FROM viruses WHERE vName = @vName;
        SELECT @MED_ID = ID FROM medicines WHERE mNAME = @mNAME;

        -- בדיקה אם החיידק והתרופה קיימים
        IF @GREM_ID IS NOT NULL AND @MED_ID IS NOT NULL
        BEGIN
            -- בדיקה אם התרופה כבר נוסתה על החיידק
            IF NOT EXISTS (
                SELECT 1 
                FROM TEST
                WHERE GREM_ID = @GREM_ID AND MEDICIN_ID = @MED_ID
            )
            BEGIN
                BEGIN TRY
                    -- הוספת הניסוי לטבלת TEST
                    INSERT INTO TEST (GREM_ID, MEDICIN_ID, TEST_DATE, REACTION_TYPE)
                    VALUES (@GREM_ID, @MED_ID, @TEST_DATE, @REACTION_TYPE);

                    -- במידה והסטטוס הוא 'dead'
                    IF @REACTION_TYPE = 'dead'
                    BEGIN
                        -- קריאה לפרוצדורה להעברת כל הניסויים לארכיון
                        EXEC COPY_TO_ARCHIVE @code_germ = @GREM_ID;

                        -- עדכון תאריך מציאת התרופה בחיידק
                        UPDATE viruses
                        SET MEDICINE_DATE = @TEST_DATE
                        WHERE ID = @GREM_ID;
                    END
                END TRY
                BEGIN CATCH
                    -- טיפול בשגיאות והוספת הודעת שגיאה לטבלת errorMessage
                    INSERT INTO errorMessage (message)
                    VALUES (ERROR_MESSAGE());
                END CATCH
            END
            ELSE
            BEGIN
                -- אם התרופה כבר נוסתה על החיידק
                INSERT INTO errorMessage (message)
                VALUES ('The medicine has already been tested on this germ.');
            END
        END
        ELSE
        BEGIN
            -- אם החיידק או התרופה לא קיימים
            INSERT INTO errorMessage (message)
            VALUES (
                CASE 
                    WHEN @GREM_ID IS NULL AND @MED_ID IS NULL THEN 'Germ and medicine do not exist.'
                    WHEN @GREM_ID IS NULL THEN 'Germ does not exist.'
                    WHEN @MED_ID IS NULL THEN 'Medicine does not exist.'
                END
            );
        END
    END
    ELSE
    BEGIN
        -- אם סטטוס הניסוי שגוי
        INSERT INTO errorMessage (message)
        VALUES ('Invalid reaction type. Allowed values are: dead, dying, alive.');
    END
END;

EXEC ADD_TEST_SQL 
    @vName = 'Virus1', 
    @mNAME = 'Medicine1', 
    @TEST_DATE = '2025-01-01', 
    @REACTION_TYPE = 'dead';

-- updateStatus שאלה 4- יצירת פרוצדורה
CREATE PROCEDURE updateStatus 
    @ID1 INT,                  -- קוד התרופה
    @ID2 INT,                  -- קוד החיידק
    @REACTION_TYPE VARCHAR(10) -- סטטוס חדש
AS
BEGIN
    -- בדיקה אם הסטטוס החדש תקין
    IF @REACTION_TYPE IN ('dead', 'dying', 'alive')
    BEGIN
        -- עדכון סטטוס הניסוי בטבלת TEST
        UPDATE TEST
        SET REACTION_TYPE = @REACTION_TYPE
        WHERE GREM_ID = @ID2 AND MEDICIN_ID = @ID1;

        -- במידה והסטטוס הוא 'dead'
        IF @REACTION_TYPE = 'dead'
        BEGIN
            -- קריאה לפרוצדורה COPY_TO_ARCHIVE להעברת כל הניסויים לארכיון
            EXEC COPY_TO_ARCHIVE @code_germ = @ID2;

            -- שליפת תאריך הניסוי שהביא למותו של החיידק
            DECLARE @LAST_TEST_DATE DATE;
            SELECT @LAST_TEST_DATE = TEST_DATE
            FROM TEST
            WHERE GREM_ID = @ID2 AND MEDICIN_ID = @ID1;

            -- עדכון תאריך מציאת התרופה בטבלת viruses
            UPDATE viruses
            SET MEDICINE_DATE = @LAST_TEST_DATE
            WHERE ID = @ID2;
        END
    END
    ELSE
    BEGIN
        -- טיפול במקרים של סטטוס שגוי
        PRINT 'Invalid reaction type. Allowed values are: dead, dying, alive.';
    END
END;

--EXEC updateStatus 
--    @ID1 = 1,               -- מזהה התרופה
--    @ID2 = 2,               -- מזהה החיידק
--    @REACTION_TYPE = 'dead'; -- סטטוס חדש




-- שאלה 5: שמירה על חיים
CREATE PROCEDURE staying_alive 
    @MedicineID INT,   -- קוד התרופה
    @GermID INT        -- קוד החיידק
AS
BEGIN
    -- משתנה לאחסון תאריך הניסוי
    DECLARE @testdate DATE;

    -- שליפת תאריך הניסוי לטובת החישוב
    SELECT @testdate = TEST_DATE
    FROM TEST
    WHERE GREM_ID = @GermID AND MEDICIN_ID = @MedicineID;

    -- בדיקה אם תאריך הניסוי נמצא
    IF @testdate IS NOT NULL
    BEGIN
        -- בדיקה אם עברו יותר מ-2 חודשים מתאריך הניסוי
        IF DATEDIFF(MONTH, @testdate, GETDATE()) > 2
        BEGIN
            -- קריאה לפרוצדורה updateStatus לשינוי הסטטוס ל-'alive'
            EXEC updateStatus 
                @ID1 = @MedicineID, 
                @ID2 = @GermID, 
                @REACTION_TYPE = 'alive';
        END
    END
    ELSE
    BEGIN
        -- הוספת הודעת שגיאה לטבלת errorMessage אם הניסוי לא נמצא
        INSERT INTO errorMessage (message)
        VALUES ('Test date not found for the given GermID and MedicineID.');
    END
END;

EXEC staying_alive 
    @MedicineID = 3, 
    @GermID = 1;

	--EXEC staying_alive 
 --   @MedicineID = 3, 
 --   @GermID = 1;


--שאלה 6- יצירת טריגר 
CREATE TRIGGER trg_dead_handling
ON TEST
AFTER UPDATE
AS
BEGIN
    -- הוספת רשומות לארכיון אם הסטטוס הפך ל-'dead'
    INSERT INTO archive (GERM_NAME, GERM_ID_A, TEST_DATE, MEDICINE_NAME, REACTION_TYPE)
    SELECT 
        v.vName, 
        i.GREM_ID, 
        i.TEST_DATE, 
        m.mNAME, 
        i.REACTION_TYPE
    FROM inserted i
    JOIN viruses v ON i.GREM_ID = v.ID
    JOIN medicines m ON i.MEDICIN_ID = m.ID
    WHERE i.REACTION_TYPE = 'dead';

    -- עדכון תאריך בטבלת viruses עבור חיידקים עם סטטוס 'dead'
    UPDATE v
    SET MEDICINE_DATE = GETDATE()
    FROM viruses v
    WHERE v.ID IN (
        SELECT GREM_ID
        FROM inserted
        WHERE REACTION_TYPE = 'dead'
    );
END;

--שאלה 7-פונקציה TEST_TO_GERM
CREATE FUNCTION TEST_TO_GERM(@GermID INT)
RETURNS INT
AS
BEGIN
    DECLARE @TestCount INT;

    -- שליפת מספר הניסויים שנעשו על החיידק
    SELECT @TestCount = COUNT(*)
    FROM TEST
    WHERE GREM_ID = @GermID;

    -- החזרת מספר הניסויים
    RETURN @TestCount;
END;

--SELECT dbo.TEST_TO_GERM(3) AS TestCountForGerm;


--שאלה 8- פונקציה GERM_FOR_VACCINE
CREATE FUNCTION GERM_FOR_VACCINE(@MedicineName VARCHAR(20))
RETURNS TABLE
AS
RETURN
(
    SELECT v.vName AS GermName
    FROM viruses v
    JOIN TEST t ON v.ID = t.GREM_ID
    JOIN medicines m ON t.MEDICIN_ID = m.ID
    WHERE m.mNAME = @MedicineName
);

SELECT * FROM dbo.GERM_FOR_VACCINE('Medicine1');


--שאלה 9-פונקציה GERM_PRENSISTENT_MOST
CREATE FUNCTION GERM_PRENSISTENT_MOST()
RETURNS @Result TABLE (GermName VARCHAR(20), TestCount INT)
AS
BEGIN
    -- שליפת החיידקים עם הכי הרבה תרופות
    INSERT INTO @Result
    SELECT v.vName, COUNT(*) AS TestCount
    FROM viruses v
    JOIN TEST t ON v.ID = t.GREM_ID
    GROUP BY v.vName
    HAVING COUNT(*) = (
        SELECT MAX(TestCount)
        FROM (
            SELECT COUNT(*) AS TestCount
            FROM TEST
            GROUP BY GREM_ID
        ) AS SubQuery
    );

    -- החזרת התוצאות
    RETURN;
END;

--SELECT * FROM dbo.GERM_PRENSISTENT_MOST();

