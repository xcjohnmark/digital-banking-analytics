-- Start from empty tables so the data can be regenerated and reloaded
DROP TABLE IF EXISTS sessions, events, transactions, accounts, users;

-- Times are Lagos local time (WAT, UTC+1), stored without a time zone so results
-- do not depend on the database's time zone setting.

-- Foreign keys keep the default ON DELETE NO ACTION: a user who has an account,
-- transactions or activity can't be deleted, so financial records are never
-- removed as a side effect of deleting a user.

CREATE TABLE users (
    user_id UUID PRIMARY KEY,
    signup_date TIMESTAMP NOT NULL,
    country VARCHAR(50) NOT NULL,
    device_model VARCHAR(100) NOT NULL,
    os VARCHAR(50) NOT NULL,
    referral_source VARCHAR(100) NOT NULL
);

CREATE TABLE accounts (
    account_id UUID PRIMARY KEY,
    user_id UUID NOT NULL UNIQUE REFERENCES users(user_id),  -- one account per user
    account_type VARCHAR(50) NOT NULL,
    account_created TIMESTAMP NOT NULL,
    kyc_level VARCHAR(20) NOT NULL,
    status VARCHAR(20) NOT NULL,
    CONSTRAINT chk_account_type CHECK (account_type IN ('Savings', 'Checking')),
    CONSTRAINT chk_kyc_level CHECK (kyc_level IN ('Tier 1', 'Tier 2', 'Tier 3')),
    CONSTRAINT chk_status CHECK (status IN ('Active', 'Dormant'))
);

CREATE TABLE transactions (
    transaction_id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(user_id),
    transaction_time TIMESTAMP NOT NULL,
    amount DECIMAL(15, 2) NOT NULL CHECK (amount > 0),
    merchant VARCHAR(100) NOT NULL,
    transaction_type VARCHAR(50) NOT NULL,
    status VARCHAR(20) NOT NULL,
    fee DECIMAL(10, 2) NOT NULL DEFAULT 0.00 CHECK (fee >= 0),
    CONSTRAINT chk_tx_type CHECK (transaction_type IN ('Transfer', 'Airtime', 'Bill Payment', 'Card Payment', 'Savings', 'Deposit')),
    CONSTRAINT chk_tx_status CHECK (status IN ('Successful', 'Failed'))
);

CREATE TABLE events (
    event_id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(user_id),
    event_time TIMESTAMP NOT NULL,
    event_name VARCHAR(100) NOT NULL
);

CREATE TABLE sessions (
    session_id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(user_id),
    login_time TIMESTAMP NOT NULL,
    logout_time TIMESTAMP NULL,
    device VARCHAR(100) NOT NULL,
    CONSTRAINT chk_session_times CHECK (logout_time IS NULL OR logout_time >= login_time)
);

-- Indexes on the columns the queries in sql/ and the notebook join and filter on
CREATE INDEX idx_transactions_user ON transactions (user_id);
CREATE INDEX idx_events_user ON events (user_id);
CREATE INDEX idx_events_name ON events (event_name);
CREATE INDEX idx_sessions_user_login ON sessions (user_id, login_time);
