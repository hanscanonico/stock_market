# frozen_string_literal: true

require "rubocop"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"
require "rubocop/rspec/shared_contexts"
require_relative "../../../../../lib/rubocop/cop/style/comment_block_length"

RSpec.describe RuboCop::Cop::Style::CommentBlockLength do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  include_context "config"

  let(:cop_config) { { "Max" => 2 } }

  it "accepts a two-line block" do
    expect_no_offenses(<<~RUBY)
      # first
      # second
      x = 1
    RUBY
  end

  it "flags a three-line block" do
    expect_offense(<<~RUBY)
      # first
      ^^^^^^^ Comment block is too long [3/2]. Keep only what the code cannot say.
      # second
      # third
      x = 1
    RUBY
  end

  it "treats a blank line as a block boundary" do
    expect_no_offenses(<<~RUBY)
      # first
      # second

      # third
      # fourth
      x = 1
    RUBY
  end

  it "ignores magic comments, directives and the shebang" do
    expect_no_offenses(<<~RUBY)
      #!/usr/bin/env ruby
      # frozen_string_literal: true
      # encoding: utf-8
      # rubocop:todo Style/Foo
      # first
      # second
      x = 1
    RUBY
  end

  it "flags indented blocks" do
    expect_offense(<<~RUBY)
      def call
        # first
        ^^^^^^^ Comment block is too long [3/2]. Keep only what the code cannot say.
        # second
        # third
        work
      end
    RUBY
  end

  it "does not count trailing comments" do
    expect_no_offenses(<<~RUBY)
      # first
      a = 1 # trailing
      # second
      # third
      b = 2
    RUBY
  end

  it "does not count hash lines inside heredocs or strings" do
    expect_no_offenses(<<~RUBY)
      sql = <<~SQL
        # one
        # two
        # three
      SQL
      text = "# a
      # b
      # c"
    RUBY
  end

  it "flags =begin/=end blocks" do
    expect_offense(<<~RUBY)
      =begin
      ^^^^^^ Avoid `=begin`/`=end` comments.
      prose
      =end
      x = 1
    RUBY
  end

  context "with a larger Max" do
    let(:cop_config) { { "Max" => 3 } }

    it "accepts a block within it" do
      expect_no_offenses(<<~RUBY)
        # first
        # second
        # third
        x = 1
      RUBY
    end
  end
end
