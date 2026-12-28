# frozen_string_literal: true

module TemplateBlocks
  # What a template has after the block of that layout, up to the other branch of its condition.
  def after_the_block(template, layout:)
    scanner = StringScanner.new(template)
    scanner.skip_until(/render layout: "#{layout}".* do %>/)
    open = 1
    until open.zero?
      scanner.skip_until(/(?=<%)/)
      tag = scanner.scan(/<%.*?%>/)
      open += 1 if tag.match?(/ do(?: \|.*\|)? %>\z|\A<% (?:if|unless) /)
      open -= 1 if tag == "<% end %>"
    end
    scanner.rest[/\A.*?(?=<% else %>|\z)/m].gsub(%r{<% end %>|</\w+>}, "").strip
  end
end
