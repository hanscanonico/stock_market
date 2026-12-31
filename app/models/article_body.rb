# frozen_string_literal: true

# A rendered article body whose h2 headings carry anchor ids, listed for the table of contents.
class ArticleBody
  Heading = Data.define(:id, :text)
  Question = Data.define(:question, :answer)
  TABLE_OF_CONTENTS_MINIMUM = 3
  LONGEST_NAME_ON_ONE_LINE = 12
  MOST_LETTERS_BESIDE_A_FIGURE = 14

  attr_reader :headings, :faq

  # The key-takeaways box is lifted out so the page can show it above the table of contents.
  def initialize(html)
    @fragment = Nokogiri::HTML5.fragment(html.to_s)
    @takeaways = @fragment.at_css(".article-takeaways")&.remove
    @headings = anchor_headings
    @faq = faq_questions
    open_tables_to_the_keyboard
    wrap_long_names
    set_words_apart_from_figures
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

  # A wide table scrolls in its frame, which some browsers only let a keyboard reach with a tabindex.
  # A group rather than a region: a guide has up to five, too many for a list of landmarks.
  def open_tables_to_the_keyboard
    taken = @fragment.css(".article-table-wrap[tabindex]").to_set { |frame| frame["aria-label"] }
    heading = I18n.t("articles.show.table")
    @fragment.css("h2, h3, .article-table-wrap:not([tabindex])").each do |node|
      next heading = node.text.squish if %w[h2 h3].include?(node.name)

      node["role"] = "group"
      node["tabindex"] = "0"
      node["aria-label"] = unique_name(node["aria-label"] || heading, taken)
    end
  end

  # Only in a guide's own tables: those of .article-data have settled which of their names wrap.
  def wrap_long_names
    (@fragment.css(".article-table-wrap tbody th") - @fragment.css(".article-data th")).each do |name|
      name.add_class("article-name-wraps") if name.text.squish.size > LONGEST_NAME_ON_ONE_LINE
    end
  end

  # Never cell by cell: neighbours of the same kind would mix the font of the text and that of the figures.
  def set_words_apart_from_figures
    (@fragment.css(".article-table-wrap table") - @fragment.css(".article-data table")).each do |table|
      cells = table.css("tbody td")
      words = side_by_side?(table) ? cells_of_words(cells) : columns(cells).select { |column| words?(column) }.flatten
      words.each { |cell| cell.add_class("article-cell-words") }
    end
  end

  # Such a table names nothing in its corner: its columns are the things compared, all of one kind.
  def side_by_side?(table) = table.at_css("thead tr > :first-child")&.text.blank?

  def cells_of_words(cells) = cells.all? { |cell| figure?(cell) } ? [] : cells
  def columns(cells) = cells.group_by { |cell| cell.xpath("count(preceding-sibling::*)") }.values
  def figure?(cell) = cell.text.match?(/\d/)

  def words?(column)
    column.none? { |cell| figure?(cell) } ||
      column.sum { |cell| cell.text.scan(/\p{L}/).size } > MOST_LETTERS_BESIDE_A_FIGURE * column.size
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

  def unique_id(base, taken) = unique(base, taken) { |number| "#{base}-#{number}" }
  def unique_name(base, taken) = unique(base, taken) { |number| "#{base} (#{number})" }

  def unique(base, taken)
    candidate = base
    number = 1
    candidate = yield(number += 1) while taken.include?(candidate)
    taken << candidate
    candidate
  end
end
