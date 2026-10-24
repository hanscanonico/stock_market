# frozen_string_literal: true

# pg_dump 17+ emits "SET transaction_timeout = 0;", which servers before 17 reject on load.
Rake::Task["db:schema:dump"].enhance do
  structure_file = Rails.root.join("db/structure.sql")
  next unless structure_file.exist?

  content = structure_file.read
  fixed = content.gsub(/^SET transaction_timeout = \d+;\n/, "")
  structure_file.write(fixed) if fixed != content
end
