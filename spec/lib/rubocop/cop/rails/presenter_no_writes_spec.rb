# frozen_string_literal: true

require "rubocop"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"
require "rubocop/rspec/shared_contexts"
require_relative "../../../../../lib/rubocop/cop/rails/presenter_no_writes"

RSpec.describe RuboCop::Cop::Rails::PresenterNoWrites do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  include_context "config"

  it "accepts reads" do
    expect_no_offenses(<<~RUBY)
      def screener
        @user.saved_screeners.find_by(id: @params[:id])
      end
    RUBY
  end

  it "flags a record write" do
    expect_offense(<<~RUBY)
      def remember
        @user.update(last_seen_at: Time.current)
              ^^^^^^ Presenters are read-side: move `update` into a service (see Presenter Pattern in CLAUDE.md).
      end
    RUBY
  end

  it "flags a write through safe navigation" do
    expect_offense(<<~RUBY)
      def touch_agent
        @agent&.touch
                ^^^^^ Presenters are read-side: move `touch` into a service (see Presenter Pattern in CLAUDE.md).
      end
    RUBY
  end

  it "flags enqueuing a job" do
    expect_offense(<<~RUBY)
      def warm
        WarmJob.perform_later
                ^^^^^^^^^^^^^ Presenters are read-side: move `perform_later` into a service (see Presenter Pattern in CLAUDE.md).
      end
    RUBY
  end

  it "ignores a receiverless method of the same name" do
    expect_no_offenses(<<~RUBY)
      def summary
        update
      end
    RUBY
  end
end
