# frozen_string_literal: true

require "rails_helper"
require "rspec/core/sandbox"

RSpec.describe ExitFailsExample do
  def sandboxed_run
    RSpec::Core::Sandbox.sandboxed do |config|
      config.output_stream = StringIO.new
      group = RSpec.describe("sandboxed group")
      yield group
      status = RSpec::Core::Runner.new(RSpec::Core::ConfigurationOptions.new([]), config).run_specs([group])
      { status: status, results: group.examples.map(&:execution_result) }
    end
  end

  def run_group(&)
    run = nil
    expect { run = sandboxed_run(&) }.not_to raise_error
    run
  end

  shared_examples "a failed example that lets the next one run" do
    it "fails it, runs the next one and ends the run with status 1" do
      expect(run[:results].map(&:status)).to eq(%i[failed passed])
      expect(run[:status]).to eq(1)
    end
  end

  context "with exit in the example" do
    let(:run) do
      run_group do |group|
        group.it("exits") { raise SystemExit.new(3, "stopped") }
        group.it("runs next") { nil }
      end
    end

    it_behaves_like "a failed example that lets the next one run"

    it "names the exit and its status and points at the line that called exit" do
      error = run[:results].first.exception
      exit_line = File.readlines(__FILE__).index { |line| line.include?("SystemExit.new(3") } + 1

      expect(error).to be_a(ExitFailsExample::UnexpectedExit)
      expect(error.message).to eq("unexpected exit with status 3: stopped")
      expect(error.backtrace.first).to start_with("#{__FILE__}:#{exit_line}:")
    end
  end

  context "with exit in a before hook" do
    let(:run) do
      run_group do |group|
        group.before { raise SystemExit, 1 if RSpec.current_example.description == "exits" }
        group.it("exits") { nil }
        group.it("runs next") { nil }
      end
    end

    it_behaves_like "a failed example that lets the next one run"
  end

  context "with exit in a let" do
    let(:run) do
      run_group do |group|
        group.let(:value) { raise SystemExit, 1 }
        group.it("exits") { value }
        group.it("runs next") { nil }
      end
    end

    it_behaves_like "a failed example that lets the next one run"
  end

  context "with exit in an after hook" do
    let(:run) do
      run_group do |group|
        group.after { raise SystemExit, 1 if RSpec.current_example.description == "exits" }
        group.it("exits") { nil }
        group.it("runs next") { nil }
      end
    end

    it_behaves_like "a failed example that lets the next one run"
  end

  context "with an exit the example expects" do
    it "still passes raise_error(SystemExit)" do
      run = run_group { |group| group.it("expects it") { expect { raise SystemExit, 2 }.to raise_error(SystemExit) } }

      expect(run[:results].map(&:status)).to eq([:passed])
      expect(run[:status]).to eq(0)
    end
  end

  context "with an interrupt" do
    it "still stops the run" do
      expect { sandboxed_run { |group| group.it("is interrupted") { raise Interrupt } } }.to raise_error(Interrupt)
    end
  end
end
