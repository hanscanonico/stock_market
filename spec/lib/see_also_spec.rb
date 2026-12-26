# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The pages to read next" do
  let(:views) { Rails.root.glob("app/views/**/*.erb").select { it.read.include?('render layout: "shared/see_also"') } }

  # What a template has after the block, up to the other branch of its condition.
  def after_the_block(template)
    scanner = StringScanner.new(template)
    scanner.skip_until(%r{render layout: "shared/see_also".* do %>})
    open = 1
    until open.zero?
      scanner.skip_until(/(?=<%)/)
      tag = scanner.scan(/<%.*?%>/)
      open += 1 if tag.match?(/ do(?: \|.*\|)? %>\z|\A<% (?:if|unless) /)
      open -= 1 if tag == "<% end %>"
    end
    scanner.rest[/\A.*?(?=<% else %>|\z)/m].gsub(%r{<% end %>|</\w+>}, "").strip
  end

  it "come last on each page that has them" do
    followed = views.to_h { |view| [view.relative_path_from(Rails.root).to_s, after_the_block(view.read)] }

    expect(followed.size).to be > 30
    expect(followed.compact_blank).to eq({})
  end
end
