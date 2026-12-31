# frozen_string_literal: true

require "rails_helper"

# A browser drops a declaration whose variable is not defined, without a warning.
RSpec.describe "CSS variables" do
  # Set by the views or by a library rather than by a stylesheet.
  let(:set_elsewhere) { %w[--dot-color --at --across --columns --down --zero --start --size --likeness] }

  let(:stylesheets) do
    files = Rails.root.glob("app/assets/stylesheets/**/*.css").reject { |file| file.basename.to_s.include?(".min.") }
    files.to_h { |file| [file.basename.to_s, file.read.gsub(%r{/\*.*?\*/}m, "")] }
  end

  it "are all defined" do
    defined = stylesheets.values.flat_map { |css| css.scan(/(?<![\w-])(--[\w-]+)\s*:/).flatten } + set_elsewhere
    undefined = stylesheets.transform_values { |css| css.scan(/var\(\s*(--[\w-]+)\s*\)/).flatten.uniq - defined }

    expect(undefined.reject { |_file, names| names.empty? }).to be_empty
  end
end
