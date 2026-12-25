# frozen_string_literal: true

module Contents
  Section = Data.define(:id, :name, :description, :entries)
  Entry = Data.define(:name, :path, :description, :length)
end
