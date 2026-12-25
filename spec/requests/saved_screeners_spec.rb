# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SavedScreeners" do
  let(:free_user) { create(:user) }
  let(:pro_user)  { create(:user, :pro) }

  let(:valid_params) do
    { saved_screener: { name: "Oversold large caps", category: "stock",
                        indicator_kind: "rsi", period: 14, output: "value",
                        comparator: "is_below", threshold: "30" } }
  end

  describe "GET /saved_screeners" do
    it "redirects guests to sign in" do
      get saved_screeners_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it "lists the current user's screens only" do
      mine = create(:saved_screener, user: pro_user, name: "Mine")
      create(:saved_screener, name: "Someone else's")
      sign_in pro_user

      get saved_screeners_path
      expect(response.body).to include(mine.name)
      expect(response.body).not_to include("Someone else")
    end

    context "with one screen more than a page holds" do
      before do
        row = build(:saved_screener, user: pro_user, name: "Newer screen", created_at: Time.current)
              .attributes.except("id", "updated_at")
        oldest_row = row.merge("name" => "Oldest screen", "created_at" => 1.day.ago)
        SavedScreener.insert_all(Array.new(Pagy::OPTIONS[:limit]) { row }.insert(1, oldest_row))
        sign_in pro_user
      end

      it "links to the second page" do
        get saved_screeners_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(href="#{saved_screeners_path(page: 2)}"))
        expect(response.body).not_to include("Oldest screen")
      end

      it "shows the remaining screen on the second page" do
        get saved_screeners_path(page: 2)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Oldest screen")
      end

      it "shows the second page in French" do
        get saved_screeners_path(page: 2), headers: { "Accept-Language" => "fr" }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Oldest screen", I18n.t("saved_screeners.index.title", locale: :fr))
      end

      it "sends a page past the last back to the first" do
        get saved_screeners_path(page: 3)

        expect(response).to redirect_to(saved_screeners_path)
      end
    end
  end

  describe "POST /saved_screeners" do
    context "with a pro user" do
      before { sign_in pro_user }

      it "creates the screen with the daily email enabled" do
        expect { post saved_screeners_path, params: valid_params }
          .to change(SavedScreener, :count).by(1)

        screener = SavedScreener.last
        expect(screener.notify).to be true
        expect(response).to redirect_to(saved_screeners_path)
      end
    end

    context "with a free user" do
      before { sign_in free_user }

      it "creates the screen with the daily email clamped off" do
        post saved_screeners_path, params: valid_params

        expect(SavedScreener.last.notify).to be false
      end

      it "rejects a second screen over the free quota" do
        create(:saved_screener, user: free_user)

        expect { post saved_screeners_path, params: valid_params }
          .not_to change(SavedScreener, :count)
      end
    end

    context "with invalid params" do
      before { sign_in pro_user }

      it "does not create and redirects back with an alert" do
        invalid = { saved_screener: valid_params[:saved_screener].merge(name: "") }

        expect { post saved_screeners_path, params: invalid }
          .not_to change(SavedScreener, :count)
        expect(response).to have_http_status(:redirect)
      end
    end
  end

  it "runs a screen with the settings saved for its indicator" do
    sign_in pro_user
    create(:saved_screener, user: pro_user, indicator_kind: "supertrend", period: nil, output: "value", comparator: "is_above",
                            threshold: 0, params: { "atr_period" => 5, "multiplier" => 2 })
    get saved_screeners_path
    query = URI(response.parsed_body.at_xpath("//a[text()='Run now']")["href"]).query

    expect(Rack::Utils.parse_nested_query(query)["params"]).to eq("atr_period" => "5", "multiplier" => "2")
  end

  describe "a screen on two lines of one indicator" do
    let(:lines) { { indicator_kind: "macd", period: 26, output: "signal", comparator: "is_below", threshold: nil, compare_kind: "macd", compare_period: 26, compare_output: "macd" } }
    let(:dates) { Array.new(200) { |i| Date.current - 199 + i } }

    before do
      sign_in pro_user
      seed_asset_values(create(:stock, symbol: "FASTER"), dates) { |_date, i| { close: 100 + ((i**2) / 100.0) } }
      seed_asset_values(create(:stock, symbol: "SLOWER"), dates) { |_date, i| { close: 1000 - ((i**2) / 100.0) } }
    end

    it "is run on both lines" do
      create(:saved_screener, user: pro_user, **lines)
      get saved_screeners_path
      get response.parsed_body.at_xpath("//a[text()='Run now']")["href"]

      expect(response.parsed_body.css(".instrument-name span:first-child").map(&:text)).to eq(["FASTER"])
    end

    it "is saved with both lines" do
      get screeners_path(lines.compact)
      fields = response.parsed_body.css("input[type=hidden][name^='saved_screener']").to_h { |field| [field["name"], field["value"]] }
      post saved_screeners_path, params: { **fields, "saved_screener[name]" => "MACD above its signal" }

      expect(SavedScreener.sole).to have_attributes(lines)
    end
  end

  describe "POST /saved_screeners with odd input" do
    let(:french) { { "Accept-Language" => "fr" } }

    def post_screen(headers: {}, **changes)
      post saved_screeners_path, params: { saved_screener: valid_params[:saved_screener].merge(changes) },
                                 headers: headers.merge("Referer" => screeners_url)
    end

    before { sign_in pro_user }

    context "with a name that is too long" do
      it "says so in English and in French", :aggregate_failures do
        post_screen(name: "a" * 81)
        expect(flash[:alert]).to eq("Name is too long (maximum is 80 characters)")

        post_screen(name: "a" * 81, headers: french)
        expect(flash[:alert]).to eq("Nom ne doit pas dépasser 80 caractères")
      end
    end

    context "with a period too large to store on an indicator that takes none" do
      it "goes back naming the period, saving nothing", :aggregate_failures do
        expect { post_screen(indicator_kind: "macd", output: "macd", period: 2**31) }.not_to change(SavedScreener, :count)

        expect(flash[:alert]).to eq("Period is invalid")
      end
    end

    context "with a comparator the form does not offer" do
      it "goes back with one error for it in English, saving nothing", :aggregate_failures do
        expect { post_screen(comparator: "bogus") }.not_to change(SavedScreener, :count)

        expect(response).to redirect_to(screeners_url)
        expect(flash[:alert]).to eq("Condition is not one of the choices on offer")
      end

      it "names it in French" do
        post_screen(comparator: "bogus", headers: french)

        expect(flash[:alert]).to eq("Condition ne fait pas partie des choix proposés")
      end
    end

    context "with a blank comparator" do
      it "reads the blank error once, in English and in French", :aggregate_failures do
        post_screen(comparator: "")
        expect(flash[:alert]).to eq("Condition can't be blank")

        post_screen(comparator: "", headers: french)
        expect(flash[:alert]).to eq("Condition doit être remplie")
      end
    end

    ["abc", "12abc", "1,5", "NaN", "Infinity"].each do |typed|
      context "with the threshold #{typed.inspect}" do
        it "goes back with one threshold error in English and French, saving nothing", :aggregate_failures do
          expect { post_screen(threshold: typed) }.not_to change(SavedScreener, :count)
          expect(flash[:alert]).to eq("Value must be a number, written with a point for decimals (for example 1.5)")

          post_screen(threshold: typed, headers: french)
          expect(flash[:alert]).to eq("Valeur doit être un nombre, avec un point pour les décimales (par exemple 1.5)")
        end
      end
    end

    context "with the threshold \"1e3\"" do
      it "saves 1000" do
        post_screen(threshold: "1e3")

        expect(SavedScreener.last.threshold).to eq(1000)
      end
    end
  end

  describe "PATCH /saved_screeners/:id with odd condition fields" do
    it "renames the screen and leaves its condition alone", :aggregate_failures do
      screener = create(:saved_screener, user: pro_user, name: "Old name", comparator: "is_below", threshold: 30)
      sign_in pro_user

      patch saved_screener_path(screener), params: { saved_screener: { name: "New name", comparator: "bogus",
                                                                       threshold: "abc" } }

      expect(response).to redirect_to(saved_screeners_path)
      expect(screener.reload).to have_attributes(name: "New name", comparator: "is_below", threshold: 30)
    end
  end

  describe "PATCH /saved_screeners/:id" do
    it "keeps notify off for a free user" do
      screener = create(:saved_screener, user: free_user)
      sign_in free_user

      patch saved_screener_path(screener), params: { saved_screener: { notify: true } }
      expect(screener.reload.notify).to be false
    end

    it "toggles active state" do
      screener = create(:saved_screener, user: pro_user)
      sign_in pro_user

      patch saved_screener_path(screener), params: { saved_screener: { active: false } }
      expect(screener.reload.active).to be false
    end

    it "leaves a switch sent blank as it was", :aggregate_failures do
      screener = create(:saved_screener, user: pro_user)
      sign_in pro_user

      %i[active notify].each do |switch|
        expect { patch saved_screener_path(screener), params: { saved_screener: { switch => "" } } }
          .not_to(change { screener.reload.public_send(switch) })
        expect(response).to redirect_to(saved_screeners_path)
      end
    end

    it "404s on another user's screen" do
      screener = create(:saved_screener, user: free_user)
      sign_in pro_user

      patch saved_screener_path(screener), params: { saved_screener: { active: false } }
      expect(response).to have_http_status(:not_found)
    end

    it "renames the screen" do
      screener = create(:saved_screener, user: pro_user, name: "Old name")
      sign_in pro_user

      patch saved_screener_path(screener), params: { saved_screener: { name: "New name" } }
      expect(screener.reload.name).to eq("New name")
      expect(response).to redirect_to(saved_screeners_path)
    end

    it "rejects a blank rename and keeps the old name" do
      screener = create(:saved_screener, user: pro_user, name: "Old name")
      sign_in pro_user

      patch saved_screener_path(screener), params: { saved_screener: { name: "" } }
      expect(screener.reload.name).to eq("Old name")
      expect(flash[:alert]).to be_present
    end
  end

  describe "DELETE /saved_screeners/:id" do
    it "deletes the screen and its matches" do
      screener = create(:saved_screener, user: pro_user)
      create(:saved_screener_match, saved_screener: screener)
      sign_in pro_user

      expect { delete saved_screener_path(screener) }
        .to change(SavedScreener, :count).by(-1)
        .and change(SavedScreenerMatch, :count).by(-1)
    end

    it "replaces the list with the empty message once the last screen is gone" do
      screener = create(:saved_screener, user: pro_user)
      sign_in pro_user

      delete saved_screener_path(screener), as: :turbo_stream

      expect(response.body).to include(ERB::Util.html_escape(I18n.t("saved_screeners.index.empty")))
    end

    it "keeps the list intact while other screens remain" do
      screener = create(:saved_screener, user: pro_user)
      create(:saved_screener, user: pro_user)
      sign_in pro_user

      delete saved_screener_path(screener), as: :turbo_stream

      expect(response.body).not_to include(ERB::Util.html_escape(I18n.t("saved_screeners.index.empty")))
    end

    it "redirects back to the referer with origin screener" do
      screener = create(:saved_screener, user: pro_user)
      sign_in pro_user

      delete saved_screener_path(screener, origin: "screener"),
             headers: { "HTTP_REFERER" => screeners_url(indicator_kind: "rsi") }
      expect(response).to redirect_to(screeners_url(indicator_kind: "rsi"))
    end
  end
end
