# frozen_string_literal: true

require "rubocop"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"
require "rubocop/rspec/shared_contexts"
require_relative "../../../../../lib/rubocop/cop/rspec/all_after_compact"

RSpec.describe RuboCop::Cop::RSpec::AllAfterCompact do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  include_context "config"

  it "asks a compacted list to hold something before `all`" do
    expect_offense(<<~RUBY)
      expect(result.compact).to all(eq(50.0))
                                ^^^^^^^^^^^^^ `all` passes on an empty list, and `compact` empties a list of nils. Use `expect(list.compact).to be_present.and all(...)`.
    RUBY

    expect_correction(<<~RUBY)
      expect(result.compact).to be_present.and all(eq(50.0))
    RUBY
  end

  it "flags a compacted list asked with `all?`" do
    expect_offense(<<~RUBY)
      expect(result.compact.all?(&:finite?)).to be true
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `all` passes on an empty list, and `compact` empties a list of nils. Use `expect(list.compact).to be_present.and all(...)`.
      expect(result.compact.all? { |value| value > 0 }).to be true
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `all` passes on an empty list, and `compact` empties a list of nils. Use `expect(list.compact).to be_present.and all(...)`.
      expect(result.compact.all? { it > 0 }).to be true
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `all` passes on an empty list, and `compact` empties a list of nils. Use `expect(list.compact).to be_present.and all(...)`.
      expect(result.compact.all? { _1 > 0 }).to be true
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `all` passes on an empty list, and `compact` empties a list of nils. Use `expect(list.compact).to be_present.and all(...)`.
    RUBY
  end

  it "accepts what an empty list fails, and a list that keeps its nils" do
    expect_no_offenses(<<~RUBY)
      expect(result.compact).to be_present.and all(eq(50.0))
      expect(result.compact).to eq([50.0])
      expect(result.compact.all?(&:finite?)).to be false
      expect(result).to all(eq(50.0))
      expect(compact).to all(eq(50.0))
      expect(compact.all?(&:finite?)).to be true
      expect(result.all?(&:finite?)).to be true
    RUBY
  end
end
