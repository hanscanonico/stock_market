# frozen_string_literal: true

require "rubocop"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"
require "rubocop/rspec/shared_contexts"
require_relative "../../../../../lib/rubocop/cop/rails/render_names_format"

RSpec.describe RuboCop::Cop::Rails::RenderNamesFormat do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  include_context "config"

  it "flags a template rendered without a format, however it is named" do
    expect_offense(<<~'RUBY')
      render :new, status: :unprocessable_content
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      render "shared/form"
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      render "forms/#{kind}"
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      render partial: "asset_select", layout: false
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      render template: "assets/show"
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      render action: :edit
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
    RUBY
  end

  it "flags a render given a block, or inside one that is not respond_to" do
    expect_offense(<<~RUBY)
      render "shared/form", &block
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      rescue_from(Missing) { render status: :not_found }
                             ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
    RUBY
  end

  it "flags a render that leaves the template to Rails" do
    expect_offense(<<~RUBY)
      render
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      render status: :not_found
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
      render layout: false
      ^^^^^^ Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`).
    RUBY
  end

  it "accepts a template with its format" do
    expect_no_offenses(<<~RUBY)
      render status: :not_found, formats: :html
      render "shared/form", formats: :html, &block
      render :new, status: :unprocessable_content, formats: :html
      render partial: "asset_select", layout: false, formats: :html
    RUBY
  end

  it "accepts a template inside respond_to, which answers 406 to other formats" do
    expect_no_offenses(<<~RUBY)
      respond_to do |format|
        format.html { render partial: "comparison_select", layout: false }
      end
    RUBY
  end

  it "accepts a render that needs no template" do
    expect_no_offenses(<<~RUBY)
      render json: data
      render xml: data
      render js: script
      render plain: "ok"
      render html: markup
      render body: data
      render inline: "ok"
      render file: path
      render turbo_stream: streams, status: :ok
      render renderable: component
      helpers.render "shared/form"
    RUBY
  end

  it "leaves alone a render it cannot read" do
    expect_no_offenses(<<~RUBY)
      render component
      render :new, **options
    RUBY
  end
end
