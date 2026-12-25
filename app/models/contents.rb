# frozen_string_literal: true

# A page that lists other pages by theme.
module Contents
  Section = Data.define(:id, :name, :description, :entries)
  Entry = Data.define(:name, :path, :description, :length)
end
