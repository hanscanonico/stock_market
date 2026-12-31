# frozen_string_literal: true

class SavedScreenersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_saved_screener, only: %i[update destroy]

  def index
    @pagy, @saved_screeners = pagy(current_user.saved_screeners.order(created_at: :desc))
    @last_matches = SavedScreeners::LastMatches.of(@saved_screeners)
    @ideas = SavedScreeners::Idea.all if @saved_screeners.empty?
  end

  def create
    @saved_screener = Screeners::SaveService.call(user: current_user, attributes: create_params)

    if @saved_screener.persisted?
      redirect_to saved_screeners_path, notice: t("saved_screeners.flash.created")
    else
      redirect_back_or_to(screeners_path, alert: @saved_screener.errors.full_messages.to_sentence)
    end
  end

  def update
    return rename if params[:saved_screener].key?(:name)

    @saved_screener.update_columns(toggle_attributes) if toggle_attributes.any?

    respond_to do |format|
      format.turbo_stream do
        @pressed = toggle_attributes.keys.first
        @last_matches = SavedScreeners::LastMatches.of([@saved_screener])
      end
      format.html { redirect_to saved_screeners_path }
    end
  end

  def destroy
    @saved_screener.destroy!

    if params[:origin] == "screener"
      redirect_back_or_to(saved_screeners_path, notice: t("saved_screeners.flash.deleted"))
      return
    end

    @remaining = current_user.saved_screeners.exists?
    @ideas = SavedScreeners::Idea.all unless @remaining

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to saved_screeners_path, notice: t("saved_screeners.flash.deleted") }
    end
  end

  private

  def rename
    if @saved_screener.update(rename_params)
      redirect_back_or_to(saved_screeners_path, notice: t("saved_screeners.flash.renamed"))
    else
      redirect_back_or_to(saved_screeners_path, alert: @saved_screener.errors.full_messages.to_sentence)
    end
  end

  def rename_params
    params.expect(saved_screener: [:name])
  end

  def set_saved_screener
    @saved_screener = current_user.saved_screeners.find(params.expect(:id))
  end

  def create_params
    params.expect(
      saved_screener: [
        :name, :category, :indicator_kind, :period, :output,
        :comparator, :threshold,
        :compare_kind, :compare_period, :compare_output,
        { params: {} }
      ]
    )
  end

  def toggle_params
    params.expect(saved_screener: %i[active notify])
  end

  # update_columns: a toggle must not be blocked by condition validations (e.g. an indicator
  # since removed from the registry).
  def toggle_attributes
    @toggle_attributes ||= begin
      attrs = toggle_params.to_h.to_h do |key, value|
        [key.to_sym, SavedScreener.type_for_attribute(key).cast(value)]
      end.compact
      attrs[:notify] = false if attrs[:notify] && cannot?(:notify_saved_screener, :asset)
      attrs
    end
  end
end
