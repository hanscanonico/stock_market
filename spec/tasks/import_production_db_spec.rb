# frozen_string_literal: true

require "rails_helper"

RSpec.describe "db:import_production rake task" do
  let(:task) { Rake::Task["db:import_production"] }

  before do
    task.reenable
  end

  it "is defined" do
    expect(task).to be_a(Rake::Task)
  end

  context "without an explicit \"y\" confirmation" do
    before do
      allow($stdin).to receive(:gets).and_return("n\n")
    end

    it "aborts before touching anything" do
      expect { task.invoke }.to raise_error(SystemExit, "Aborted.")
        .and output(/DROP your local development database/).to_stdout
        .and output("Aborted.\n").to_stderr
    end
  end

  context "with an empty confirmation" do
    before do
      allow($stdin).to receive(:gets).and_return("\n")
    end

    it "aborts before touching anything" do
      expect { task.invoke }.to raise_error(SystemExit, "Aborted.")
        .and output(/DROP your local development database/).to_stdout
        .and output("Aborted.\n").to_stderr
    end
  end
end
