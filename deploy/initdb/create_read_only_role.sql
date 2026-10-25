-- Role behind bin/prod_sql. No password, so it can only log in over the container's trusted local socket.
CREATE ROLE read_only LOGIN;
GRANT pg_read_all_data TO read_only;
ALTER ROLE read_only SET default_transaction_read_only = on;
ALTER ROLE read_only SET statement_timeout = '30s';
