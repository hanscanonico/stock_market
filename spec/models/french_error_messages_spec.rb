# frozen_string_literal: true

require "rails_helper"

RSpec.describe "French validation messages" do
  # The variables of each message, by key: { "errors.messages.too_long.other" => ["%{count}"] }.
  def messages(tree, path = [])
    return { path.join(".") => tree.to_s.scan(/%\{\w+\}/).sort } unless tree.is_a?(Hash)

    tree.reduce({}) { |all, (key, value)| all.merge(messages(value, [*path, key])) }
  end

  { "activemodel" => "active_model", "activerecord" => "active_record" }.each do |gem, folder|
    it "cover every message that #{gem} has in English, with the same variables" do
      file = File.join(Gem.loaded_specs.fetch(gem).full_gem_path, "lib/#{folder}/locale/en.yml")
      english = messages(YAML.load_file(file).fetch("en"))
      french = messages(I18n.backend.translations(do_init: true).fetch(:fr))

      expect(english).not_to be_empty
      expect(french).to include(english)
    end
  end
end
