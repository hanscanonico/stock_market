# frozen_string_literal: true

# RSpec lets SystemExit through, which ends the run early, often with status 0. A global around hook would catch it
# too late: rspec-rails' own around hook has no ensure, and would skip the rollback of the test transaction.
module ExitFailsExample
  class UnexpectedExit < StandardError; end

  def instance_exec(...)
    super
  rescue SystemExit => e
    raise UnexpectedExit, "unexpected exit with status #{e.status}: #{e.message}", e.backtrace
  end
end

RSpec::Core::ExampleGroup.prepend(ExitFailsExample)
RSpec.configure { |config| config.backtrace_exclusion_patterns << %r{spec/support/exit_fails_example\.rb} }
