# frozen_string_literal: true

# A rendered article body whose h2 headings carry anchor ids, listed for the table of contents.
class ArticleBody
  Heading = Data.define(:id, :text)
  TABLE_OF_CONTENTS_MINIMUM = 3

  attr_reader :headings

  # The key-takeaways box is lifted out so the page can show it above the table of contents.
  def initialize(html)
    @fragment = Nokogiri::HTML5.fragment(html.to_s)
    @takeaways = @fragment.at_css(".article-takeaways")&.remove
    @headings = anchor_headings
  end

  def table_of_contents?
    headings.size >= TABLE_OF_CONTENTS_MINIMUM
  end

  def takeaways?
    @takeaways.present?
  end

  # Both fragments are the app's own rendered templates, already escaped by ERB.
  def to_html
    ActiveSupport::SafeBuffer.new(@fragment.to_html)
  end

  def takeaways_html
    ActiveSupport::SafeBuffer.new(@takeaways&.to_html.to_s)
  end

  private

  def anchor_headings
    taken = Set.new
    @fragment.css("h2").map do |node|
      node["id"] = unique_id(node["id"].presence || node.text.parameterize.presence || "section", taken)
      Heading.new(id: node["id"], text: node.text.squish)
    end
  end

  def unique_id(base, taken)
    candidate = base
    suffix = 1
    candidate = "#{base}-#{suffix += 1}" while taken.include?(candidate)
    taken << candidate
    candidate
  end
end
