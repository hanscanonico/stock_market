# frozen_string_literal: true

require "open3"
require "tmpdir"

RSpec.describe "RuboCop in a worktree inside another checkout" do
  def write(path, content)
    path.dirname.mkpath
    path.write(content)
  end

  let(:project_root_file) { File.read(File.expand_path("../../../lib/rubocop/own_project_root.rb", __dir__)) }

  it "loads the worktree's configuration alone" do
    Dir.mktmpdir do |dir|
      outer = Pathname(dir).realpath
      worktree = outer.join("worktrees/mine")
      write(outer.join("Gemfile"), "")
      write(outer.join(".rubocop.yml"), "require: ./outer\n")
      write(outer.join("outer.rb"), "warn 'outer configuration loaded'\n")
      write(worktree.join("Gemfile"), "")
      write(worktree.join(".rubocop.yml"), "require: ./lib/rubocop/own_project_root\nAllCops:\n  DisabledByDefault: true\n")
      write(worktree.join("lib/rubocop/own_project_root.rb"), project_root_file)
      write(worktree.join("code.rb"), "puts 1\n")

      output, status = Open3.capture2e("bundle", "exec", "rubocop", "--cache", "false", "code.rb", chdir: worktree.to_s)

      expect(output).to include("1 file inspected, no offenses detected")
      expect(output).not_to include("outer configuration loaded")
      expect(status).to be_success
    end
  end
end
