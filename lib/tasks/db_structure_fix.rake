# frozen_string_literal: true

# pg_dump 17+ emits "SET transaction_timeout = 0;" which PostgreSQL 14 does not
# recognize. Strip it from structure.sql after every schema dump so the test DB
# can load the file without errors.
Rake::Task["db:schema:dump"].enhance do
  structure_file = Rails.root.join("db/structure.sql")
  next unless structure_file.exist?

  content = structure_file.read
  fixed = content.gsub(/^SET transaction_timeout = \d+;\n/, "")
  structure_file.write(fixed) if fixed != content
end
