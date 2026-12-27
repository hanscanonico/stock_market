# frozen_string_literal: true

require "rubocop"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"
require "rubocop/rspec/shared_contexts"
require_relative "../../../../../lib/rubocop/cop/rails/english_date_names"

RSpec.describe RuboCop::Cop::Rails::EnglishDateNames do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  include_context "config"

  it "flags a month name" do
    expect_offense(<<~RUBY)
      date.strftime("%B %Y")
           ^^^^^^^^ `strftime` writes this in English in every locale. Use `I18n.l` (`l` in views and helpers) with `%B`, `%b` or numbers.
    RUBY
  end

  it "flags it after a safe navigation" do
    expect_offense(<<~RUBY)
      date&.strftime("%d %b %Y")
            ^^^^^^^^ `strftime` writes this in English in every locale. Use `I18n.l` (`l` in views and helpers) with `%B`, `%b` or numbers.
    RUBY
  end

  it "flags it beside an interpolation" do
    expect_offense(<<~'RUBY')
      "#{date.strftime("%B #{year}")} #{date.strftime("#{day} %b")}"
              ^^^^^^^^ `strftime` writes this in English in every locale. Use `I18n.l` (`l` in views and helpers) with `%B`, `%b` or numbers.
                                             ^^^^^^^^ `strftime` writes this in English in every locale. Use `I18n.l` (`l` in views and helpers) with `%B`, `%b` or numbers.
    RUBY
  end

  it "reads the text after an interpolation as well as before it" do
    expect_offense(<<~'RUBY')
      time.strftime("%Y #{separator} %B")
           ^^^^^^^^ `strftime` writes this in English in every locale. Use `I18n.l` (`l` in views and helpers) with `%B`, `%b` or numbers.
    RUBY
  end

  ["%A", "%B", "%a", "%b", "%h", "%p", "%P", "%c", "%Ec", "%r", "%v", "%+",
   "%^b", "%-B", "%#p", "%010B", "%_10B", "%0^b", "%%%B"].each do |directive|
    it "flags #{directive}, which writes a name" do
      expect(inspect_source("time.strftime('%Y #{directive}')").size).to eq(1)
      expect(DateTime.new(2026, 12, 23, 15).strftime(directive)).to match(/Wed|Dec|PM/i)
    end
  end

  ["%Y-%m-%d", "%d/%m/%Y", "%-d %H:%M:%S", "%F %T %z", "%s%L", "%Ex %Oy", "%%B", "%%%%B", "100%% B"].each do |format|
    it "accepts #{format}" do
      expect(inspect_source("time.strftime('#{format}')")).to be_empty
    end
  end

  it "accepts a format it cannot read, and a call without one" do
    expect_no_offenses(<<~'RUBY')
      date.strftime(format)
      date.strftime("%Y #{t("%B")}")
      date.strftime
    RUBY
  end
end
