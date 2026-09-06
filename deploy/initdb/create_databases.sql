-- The three Rails multi-DB siblings derived from DATABASE_URL in config/database.yml.
-- The primary database (vantageledger) is created by the postgres image via POSTGRES_DB.
CREATE DATABASE vantageledger_cache OWNER vantageledger;
CREATE DATABASE vantageledger_queue OWNER vantageledger;
CREATE DATABASE vantageledger_cable OWNER vantageledger;
