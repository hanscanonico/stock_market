# frozen_string_literal: true

class SavedScreenersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_saved_screener, only: %i[update destroy]

  def index
    @pagy, @saved_screeners = pagy(current_user.saved_screeners.order(created_at: :desc))
  end

  def create
    @saved_screener = current_user.saved_screeners.build(create_params)

    if @saved_screener.save
      redirect_to saved_screeners_path, notice: t("saved_screeners.flash.created")
    else
      redirect_back fallback_location: screeners_path,
                    alert: @saved_screener.errors.full_messages.to_sentence
    end
  end

  def update
    @saved_screener.update!(toggle_params)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to saved_screeners_path }
    end
  end

  def destroy
    @saved_screener.destroy!

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to saved_screeners_path, notice: t("saved_screeners.flash.deleted") }
    end
  end

  private

  def set_saved_screener
    @saved_screener = current_user.saved_screeners.find(params[:id])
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
end
