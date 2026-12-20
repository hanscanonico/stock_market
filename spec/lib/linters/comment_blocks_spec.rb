# frozen_string_literal: true

require_relative "../../../lib/linters/comment_blocks"

RSpec.describe Linters::CommentBlocks do
  def offenses(path, source)
    described_class.new(path, source).offenses.map { |offense| [offense.line, offense.length] }
  end

  context "with CSS" do
    it "flags a block comment spanning three lines" do
      expect(offenses("a.css", "/*\n * Forms\n */\n.form { color: red; }\n")).to eq([[1, 3]])
    end

    it "joins consecutive one-line comments into one block" do
      expect(offenses("a.css", "/* a */\n/* b */\n/* c */\n.x {}\n")).to eq([[1, 3]])
    end

    it "accepts two comment lines" do
      expect(offenses("a.css", "/* keep in sync with app-tokens.css,\n   which owns the palette */\n.x {}\n")).to be_empty
    end

    it "does not count a comment trailing a declaration" do
      expect(offenses("a.css", "/* a */\n/* b */\n.x { color: red; } /* c */\n")).to be_empty
    end

    it "lets code after a closing marker end the block" do
      expect(offenses("a.css", "/* a\n b */ .x {}\n/* c */\n")).to be_empty
    end
  end

  context "with JS" do
    it "flags three line comments" do
      expect(offenses("a.js", "// a\n// b\n// c\nfoo()\n")).to eq([[1, 3]])
    end

    it "lets a blank line split blocks" do
      expect(offenses("a.js", "// a\n// b\n\n// c\nfoo()\n")).to be_empty
    end

    it "ignores a URL inside code" do
      expect(offenses("a.js", "// a\n// b\nfetch('https://x.test')\n")).to be_empty
    end
  end

  context "with ERB" do
    it "flags a multi-line ERB comment" do
      expect(offenses("a.html.erb", "<%#\n  Locals:\n    f - form\n%>\n<div></div>\n")).to eq([[1, 4]])
    end

    it "counts HTML comments" do
      expect(offenses("a.html.erb", "<!-- a -->\n<!-- b -->\n<!-- c -->\n")).to eq([[1, 3]])
    end
  end

  context "with a bin script" do
    it "exempts the shebang and the frozen string literal comment" do
      expect(offenses("bin/x", "#!/usr/bin/env ruby\n# frozen_string_literal: true\n# a\n# b\nputs 1\n")).to be_empty
    end

    it "flags a usage paragraph" do
      expect(offenses("bin/x", "#!/bin/bash\n# a\n# b\n# c\necho\n")).to eq([[2, 3]])
    end
  end

  it "ignores file types it has no syntax for" do
    expect(offenses("a.rb", "# a\n# b\n# c\n")).to be_empty
  end
end
