CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    balance DECIMAL(10, 2) DEFAULT 0.00
);
CREATE TABLE products (
    id SERIAL PRIMARY KEY,
    shop VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);-- Insert test data
INSERT INTO accounts (name, balance) VALUES
    ('Alice', 1000.00),
    ('Bob', 500.00),
    ('Wally', 750.00);
INSERT INTO products (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);
--task 1
BEGIN;
UPDATE accounts SET balance = balance - 100.00
    WHERE name = 'Alice';
UPDATE accounts SET balance = balance + 100.00
    WHERE name = 'Bob';
COMMIT;

--a. Alice = 900.00, Bob = 600.00
--b. If only one step runs, the data becomes wrong: money disappears or appears from nowhere. A transaction guarantees atomicity: either both UPDATEs happen or neither does
--c. Alice would already be debited 100, but Bob would never receive it. The 100 is lost and data integrity is broken.

--task 2
BEGIN;
UPDATE accounts SET balance = balance - 500.00 WHERE name = 'Alice';
SELECT * FROM accounts WHERE name = 'Alice';
ROLLBACK;
SELECT * FROM accounts WHERE name = 'Alice';

--a. After the UPDATE but before ROLLBACK: 400.00 (900 − 500). On a fresh database: 500.00
--b. After ROLLBACK: 900.00 (back to the value before the transaction began). On a fresh database: 1000.00.
--c. 1an error in the middle of a multi-step process, 2a business rule violation, 3user cancellation or a timeout, 4a database constraint violation

--task 3
BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
SAVEPOINT my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
ROLLBACK TO my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Wally';
COMMIT;

--1 900	500	750
--2 900	600	750
--3 900	500	750
--4 900	500	850

--a. Alice 800, Bob 600, Wally 850
--b. Yes, temporarily inside the transaction, but not in the final state: ROLLBACK TO my_savepoint undid everything after the savepoint. Bob is unchanged compared to before that operation.
--c. you can undo only part of the work and keep earlier steps, no need to start over convenient for error handling in complex procedures.

--task 4
--a. Scenario A: before T2 commits, T1 sees Coke and Pepsi; after T2 commits, only Fanta.
--b. Scenario B: T1 sees Coke and Pepsi the whole time.
/* READ COMMITTED: each statement sees data committed as of the start of that statement. Two identical SELECTs can return different results (non-repeatable reads, phantoms).
SERIALIZABLE: the transaction sees one consistent snapshot for its entire life and behaves as if transactions ran strictly one after another. On conflicts, PostgreSQL may raise could not serialize access due to read/write dependencies..., and the transaction must be retried. */
--task 5
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';

SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';
COMMIT;

BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
COMMIT;

--a. No. In PostgreSQL, REPEATABLE READ works from a snapshot taken at the first query.
--b When a transaction runs the same conditional query (WHERE shop = ...) twice, and between the runs another transaction inserted (or deleted) rows matching the condition. The second result contains "phantom" rows.
--c By the SQL standard, only SERIALIZABLE. But PostgreSQL doesn't allow phantoms even at REPEATABLE READ (thanks to snapshots), so your experiment will show no phantom. In your answer, write both: "by the standard, SERIALIZABLE; in PostgreSQL, REPEATABLE READ as well."
--task 6
BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT * FROM products WHERE shop = 'Joe''s Shop';
-- T2 does UPDATE but doesn't commit
SELECT * FROM products WHERE shop = 'Joe''s Shop';
-- T2 does ROLLBACK
SELECT * FROM products WHERE shop = 'Joe''s Shop';
COMMIT;

BEGIN;
UPDATE products SET price = 99.99 WHERE product = 'Fanta';
ROLLBACK;
--a. No, not in PostgreSQL. On a DBMS with true READ UNCOMMITTED (e.g., SQL Server), T1 would see 99.99 between the UPDATE and the ROLLBACK, which is the problem: data that never officially existed.
--b. Reading data modified by another transaction that has not yet committed it. If that transaction later rolls back, you acted on data that never existed.
--c. you can make decisions based on nonexistent data (reports, calculations, payments); it breaks consistency and the "I" in ACID; errors can cascade: you may write wrong data based on wrong data; the speed gain is minimal compared to the risk.

--ex1
DO $$
DECLARE
    bob_balance DECIMAL(10,2);
BEGIN
    SELECT balance INTO bob_balance
    FROM accounts WHERE name = 'Bob' FOR UPDATE;

    IF bob_balance < 200.00 THEN
        RAISE EXCEPTION 'Insufficient funds: Bob has %, needs 200', bob_balance;
    END IF;

    UPDATE accounts SET balance = balance - 200.00 WHERE name = 'Bob';
    UPDATE accounts SET balance = balance + 200.00 WHERE name = 'Wally';
END $$;


BEGIN;
SELECT balance FROM accounts WHERE name = 'Bob' FOR UPDATE;

UPDATE accounts SET balance = balance - 200.00 WHERE name = 'Bob';
UPDATE accounts SET balance = balance + 200.00 WHERE name = 'Wally';
COMMIT;


--ex2
BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
SAVEPOINT sp1;
UPDATE products SET price = 5.00 WHERE product = 'Sprite';
SAVEPOINT sp2;
DELETE FROM products WHERE product = 'Sprite';
ROLLBACK TO sp1;
COMMIT;

SELECT * FROM products;

--ex3
BEGIN;
SELECT balance FROM accounts WHERE name = 'Alice' FOR UPDATE;
-- T2 will wait here
UPDATE accounts SET balance = balance - 700 WHERE name = 'Alice';
COMMIT;

--4
SELECT MAX(price) FROM products WHERE shop = 'Joe''s Shop';

DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);

SELECT MIN(price) FROM products WHERE shop = 'Joe''s Shop';

BEGIN;
DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price) FROM products WHERE shop = 'Joe''s Shop';
SELECT MIN(price) FROM products WHERE shop = 'Joe''s Shop';
COMMIT;

