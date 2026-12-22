# frozen_string_literal: true

# pg_dump 17+ emits "SET transaction_timeout = 0;", which servers before 17 reject on load.
module PortableStructureDump
  def structure_dump(configuration, *arguments)
    super

    path = Pathname(arguments.first)
    content = path.read
    fixed = content.gsub(/^SET transaction_timeout = \d+;\n/, "")
    path.write(fixed) if fixed != content
  end
end

ActiveRecord::Tasks::DatabaseTasks.singleton_class.prepend(PortableStructureDump)
