# frozen_string_literal: true

# pg_dump 17+ emits "SET transaction_timeout = 0;", which servers before 17 reject on load.
Rake::Task["db:schema:dump"].enhance do
  Rails.root.glob("db/*structure.sql").each do |structure_file|
    content = structure_file.read
    fixed = content.gsub(/^SET transaction_timeout = \d+;\n/, "")
    structure_file.write(fixed) if fixed != content
  end
end
