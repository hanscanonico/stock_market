# frozen_string_literal: true

# A rendered article body whose h2 headings carry anchor ids, listed for the table of contents.
class ArticleBody
  Heading = Data.define(:id, :text)
  Question = Data.define(:question, :answer)
  TABLE_OF_CONTENTS_MINIMUM = 3

  attr_reader :headings, :faq

  # The key-takeaways box is lifted out so the page can show it above the table of contents.
  def initialize(html)
    @fragment = Nokogiri::HTML5.fragment(html.to_s)
    @takeaways = @fragment.at_css(".article-takeaways")&.remove
    @headings = anchor_headings
    @faq = faq_questions
    [@fragment, @takeaways].compact.each { |part| keep_french_spaces(part) }
  end

  def table_of_contents?
    headings.size >= TABLE_OF_CONTENTS_MINIMUM
  end

  def faq?
    faq.any?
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

  def keep_french_spaces(part)
    part.xpath(".//text()[not(ancestor::script)]").each { |node| node.content = FrenchSpacing.keep(node.content) }
  end

  def anchor_headings
    taken = Set.new
    @fragment.css("h2").map do |node|
      node["id"] = unique_id(node["id"].presence || node.text.parameterize.presence || "section", taken)
      Heading.new(id: node["id"], text: FrenchSpacing.keep(node.text.squish))
    end
  end

  # The FAQ runs from h2#faq to the next h2: each h3 is a question, the elements up to the next h3 its answer.
  def faq_questions
    heading = @fragment.at_css("h2#faq")
    return [] unless heading

    section = heading.xpath("following-sibling::*").take_while { |node| node.name != "h2" }
    section.slice_before { |node| node.name == "h3" }.filter_map do |question, *answer|
      next unless question.name == "h3"

      Question.new(question: question.text.squish, answer: answer.map { |node| node.text.squish }.join(" "))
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
