# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Subscriptions" do
  describe "GET /pricing" do
    before do
      create_list(:stock, 2)
      create(:crypto)
      sign_in create(:user)
    end

    context "with a visitor who has no account" do
      before { sign_out :user }

      it "shows both plans and the price, in either language, open to search engines" do
        { "/pricing" => ["€0/month", "Launch price", "€5/month", "Your price doesn't go up while you stay subscribed.", "Create a free account"],
          "/fr/pricing" => ["0 €/mois", "Prix de lancement", "5 €/mois", "Votre prix n'augmente pas tant que dure votre abonnement.", "Créer un compte gratuit"] }.each do |path, texts|
          get path

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body.text.tr("\u00a0", " ")).to include(*texts)
          expect(response.body).not_to include('content="noindex')
          expect(response.parsed_body.at_css("link[rel=canonical]")["href"]).to end_with(path)
        end
      end

      it "ends on the ways to start, in either language", :aggregate_failures do
        { "/pricing" => ["Subscribe to Pro", "Try Pro free for 7 days", "Create a free account",
                         "Pro renews by itself. Cancel at any time from your account page. The trial needs no card."],
          "/fr/pricing" => ["S'abonner à Pro", "Essai gratuit de 7 jours", "Créer un compte gratuit",
                            "Vous pouvez résilier à tout moment depuis la page de votre compte. L'essai se fait sans carte bancaire."] }.each do |path, (*ways, terms)|
          get path

          ending = response.parsed_body.at_css(".pricing-page > :last-child")
          expect(ending.css(".btn").map { it.text.squish }).to match(ways.map { start_with(it) })
          expect(ending.text.squish).to end_with(terms)
        end
      end

      it "tells search engines the price of the page", :aggregate_failures do
        { "/pricing" => "Pro for €5 a month", "/fr/pricing" => "Pro pour 5 € par mois" }.each do |path, price|
          get path

          expect(response.parsed_body.at_css("meta[name=description]")["content"].tr("\u00a0", " ")).to include(price)
        end
      end

      it "crosses out the regular price, and names both prices to a screen reader", :aggregate_failures do
        { "/pricing" => ["Old price: €9", "Current price: €5/month"],
          "/fr/pricing" => ["Ancien prix : 9 €", "Prix actuel : 5 €/mois"] }.each do |path, (old, current)|
          get path
          price = response.parsed_body.at_css(".pricing-plan-pro .pricing-price")

          expect(price.at_css("s").text.tr("\u00a0", " ").squish).to eq(old)
          expect(price.text.tr("\u00a0", " ").squish).to eq("#{old} #{current}")
        end
      end

      it "promises the money back beside the plans, in either language", :aggregate_failures do
        { "/pricing" => ["30-day money-back guarantee.", "within 30 days of your first payment"],
          "/fr/pricing" => ["Satisfait ou remboursé pendant 30 jours.", "dans les 30 jours qui suivent votre premier paiement"] }.each do |path, texts|
          get path
          promises = response.parsed_body.at_css(".pricing-plans .pricing-promises")

          expect(promises.text.squish).to include(*texts)
          expect(promises.at_css("a[href='mailto:support@vantage-ledger.com']")).to be_present
        end
      end

      it "says in each plan what it holds", :aggregate_failures do
        { "/pricing" => ["10 tests a day, 1 alert and 1 saved search.",
                         "No limit* on tests, alerts and saved searches, and an email when your searches find new stocks."],
          "/fr/pricing" => ["10 tests par jour, 1 alerte et 1 recherche enregistrée.",
                            "Tests, alertes et recherches enregistrées sans limite*, et un e-mail quand vos recherches trouvent de nouvelles actions."] }
          .each do |path, sums|
          get path

          expect(response.parsed_body.css(".pricing-plan-sum").map { it.text.tr("\u00a0", " ") }).to eq(sums)
          expect(response.parsed_body.at_css(".pricing-plan-sum a[href='#fair_use']")).to be_present
        end
      end

      it "gives each price in dollars to those who read the site in English", :aggregate_failures do
        create(:foreign_exchange, symbol: "EURUSD=X", current_price: 1.1, current_price_date: Date.yesterday)

        get "/pricing"
        %w[monthly yearly].zip(%w[$5.50 $44.00]) do |billing, price|
          expect(response.parsed_body.css(".pricing-plan-pro .pricing-dollars.pricing-#{billing}").map(&:text))
            .to eq(["About #{price} at the current exchange rate"])
        end
        get "/fr/pricing"
        expect(response.parsed_body.css(".pricing-dollars")).to be_empty
      end

      it "shows no email that the last close gives nothing to say in" do
        get new_subscription_path

        expect(response.parsed_body.at_css(".pricing-emails")).to be_nil
      end

      context "with stocks that fell enough at the last close" do
        before do
          dates = Array.new(60) { |i| Date.new(2026, 12, 18) - (59 - i) }
          %w[DROP FALL].each do |symbol|
            close = 100.0
            seed_asset_values(create(:stock, symbol: symbol, name: "#{symbol.capitalize} Inc."), dates) do |_date, i|
              { close: close += i == 59 ? -15.0 : (-1.0)**i }
            end
          end
        end

        it "shows the alert email and the saved-screen email they lead to, in either language", :aggregate_failures do
          { "/pricing" => ["DROP: RSI (14) crosses below 30", "2 new matches on your saved searches", "2 new matches on “Oversold US stocks”"],
            "/fr/pricing" => ["DROP", "Actions américaines survendues"] }.each do |path, texts|
            get path
            emails = response.parsed_body.css(".sample-email")

            expect(emails.size).to eq(2)
            expect(emails.text.squish).to include("Drop Inc. (DROP)", "FALL — Fall Inc.", *texts)
          end
        end

        it "counts the matches it leaves out" do
          stub_const("SavedScreeners::SampleEmail::ROWS", 1)
          get new_subscription_path

          expect(response.parsed_body.css(".sample-email-matches li").map { |row| row.text.squish }).to match([/\ADROP — Drop Inc\. \d+\.\d\d\z/, "and 1 more"])
        end
      end

      it "offers to pay by the month or by the year, and says what the year saves", :aggregate_failures do
        { "/pricing" => ["€5 a month", "€40 a year Save €20"], "/fr/pricing" => ["5 € par mois", "40 € par an Économisez 20 €"] }.each do |path, choices|
          get path
          labels = response.parsed_body.css(".pricing-billings label")

          expect(labels.map { |label| label.text.tr("\u00a0", " ").squish }).to eq(choices)
          expect(labels.css("input[checked]").map { |input| input["value"] }).to eq(["monthly"])
        end
      end

      it "names no current plan" do
        get new_subscription_path

        expect(response.body).not_to include(I18n.t("subscriptions.new.current_plan"))
      end

      it "sends no funnel event" do
        allow(Funnel::TrackService).to receive(:call)
        get new_subscription_path

        expect(Funnel::TrackService).not_to have_received(:call)
      end
    end

    it "answers the old address with a permanent redirect, keeping the language" do
      get "/subscription/new"
      expect(response).to redirect_to("/pricing")
      expect(response).to have_http_status(:moved_permanently)

      get "/fr/subscription/new"
      expect(response).to redirect_to("/fr/pricing")
    end

    it "states how many instruments and indicators the app really has" do
      get new_subscription_path

      expect(response.body).to include("Current prices and full history of 3 instruments")
      expect(response.body).to include("48 technical chart indicators")
    end

    it "states them in French on the French page" do
      get new_subscription_path(locale: "fr")

      expect(response.body).to include("Prix actuels et historique complet de 3 instruments")
      expect(response.body).to include("48 indicateurs techniques")
    end

    it "leaves out those that no longer trade" do
      create(:stock, current_price_date: Date.current - 1)
      create(:stock, current_price_date: 1.month.ago)
      get new_subscription_path

      expect(response.body).to include("full history of 4 instruments")
    end

    it "separates the thousands as each language does", :aggregate_failures do
      allow(Asset).to receive(:still_quoted).and_return(instance_double(ActiveRecord::Relation, count: 1072))

      get new_subscription_path
      expect(response.body).to include("full history of 1,072 instruments")

      get new_subscription_path(locale: "fr")
      expect(response.parsed_body.text).to match(/historique complet de 1[[:space:]]072 instruments/)
    end
  end

  describe "GET /subscription/cancel, where Stripe's back link leads" do
    it "goes back to the prices in the member's language, with the plan they had chosen", :aggregate_failures do
      sign_in create(:user, locale: "fr")
      get cancel_subscription_path(billing: "yearly")

      expect(response).to redirect_to("/fr/pricing?billing=yearly")
      expect(flash[:alert]).to eq("Paiement annulé. Vous pouvez passer à Pro à tout moment.")
    end
  end

  describe "POST /subscription" do
    describe "#create" do
      context "with a visitor who has no account" do
        it "asks them to sign up, then brings them back to the price without charging anything" do
          user = create(:user)
          expect(Stripe::Checkout::Session).not_to receive(:create)

          post subscription_path
          expect(response).to redirect_to(new_user_registration_path)
          expect(flash[:notice]).to eq(I18n.t("gates.subscription_signup"))

          post user_session_path, params: { user: { email: user.email, password: user.password } }
          expect(response).to redirect_to(new_subscription_path)
        end

        it "brings them back to the yearly plan if they had chosen it" do
          user = create(:user)
          post subscription_path, params: { billing: "yearly" }
          post user_session_path, params: { user: { email: user.email, password: user.password } }
          follow_redirect!

          expect(response.parsed_body.at_css(".pricing-billings input[checked]")["value"]).to eq("yearly")
        end

        it "keeps their language, whatever their browser prefers" do
          user = create(:user)
          get "/fr/pricing"
          post response.parsed_body.at_css("form[action$='/subscription']")["action"], headers: { "Accept-Language" => "en" }
          expect(flash[:notice]).to eq(I18n.t("gates.subscription_signup", locale: :fr))

          post user_session_path, params: { user: { email: user.email, password: user.password } }
          expect(response).to redirect_to("/fr/pricing")
        end
      end

      context "when user has no stripe_customer_id" do
        let(:user) { create(:user) }

        before { sign_in user }

        it "creates a checkout session without calling Stripe::Subscription.list" do
          session_double = double(url: "https://checkout.stripe.com/pay/cs_test_123")
          expect(Stripe::Subscription).not_to receive(:list)
          allow(Stripe::Checkout::Session).to receive(:create).and_return(session_double)

          post subscription_path
          expect(response).to redirect_to("https://checkout.stripe.com/pay/cs_test_123")
          expect(Stripe::Checkout::Session).to have_received(:create)
        end

        it "takes the launch coupon off the regular price" do
          allow(Rails.application.credentials).to receive(:stripe).and_return(price_id_monthly: "price_nine_euros")
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

          post subscription_path

          expect(Stripe::Checkout::Session).to have_received(:create)
            .with(hash_including(line_items: [{ price: "price_nine_euros", quantity: 1 }], discounts: [{ coupon: "launch-price" }]))
        end

        it "charges the yearly price as it is, without the coupon", :aggregate_failures do
          allow(Stripe::Price).to receive(:list).with(hash_including(lookup_keys: ["pro-yearly"])).and_return(double(data: [double(id: "price_forty_euros")]))
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

          post subscription_path, params: { billing: "yearly" }

          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_including(line_items: [{ price: "price_forty_euros", quantity: 1 }]))
          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_excluding(:discounts))
        end

        it "charges by the month if asked for a plan that doesn't exist" do
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

          post subscription_path, params: { billing: "weekly" }

          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_including(discounts: [{ coupon: "launch-price" }]))
        end

        it "pre-fills the checkout with the account email" do
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

          post subscription_path

          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_including(customer_email: user.email))
          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_excluding(:customer))
        end
      end

      context "when user has an existing live subscription" do
        let(:user) { create(:user, :with_stripe) }

        before do
          sign_in user
          allow(Stripe::Subscription).to receive(:list).and_return(
            double(data: [double(status: "active")])
          )
        end

        it "redirects to account page with already_subscribed flash and does not call Checkout" do
          expect(Stripe::Checkout::Session).not_to receive(:create)

          post subscription_path
          expect(response).to redirect_to(edit_user_registration_path)
          follow_redirect!
          expect(response.body).to include(I18n.t("subscriptions.already_subscribed"))
        end
      end

      describe "the subscription a Stripe customer already has" do
        def checkout_with_a_subscription(status)
          sign_in create(:user, :with_stripe)
          allow(Stripe::Subscription).to receive(:list).and_return(double(data: [double(status: status)]))
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))
          post subscription_path
        end

        %w[active trialing past_due unpaid incomplete].each do |status|
          it "blocks a second one while it is #{status}", :aggregate_failures do
            checkout_with_a_subscription(status)

            expect(response).to redirect_to(edit_user_registration_path)
            expect(Stripe::Checkout::Session).not_to have_received(:create)
            expect(Stripe::Subscription).to have_received(:list).with(hash_including(status: "all"))
          end
        end

        %w[canceled incomplete_expired].each do |status|
          it "leaves the way to a new one once it is #{status}" do
            checkout_with_a_subscription(status)

            expect(response).to redirect_to("https://checkout.stripe.com/x")
          end
        end
      end

      context "when user has a stripe_customer_id but no live subscriptions" do
        let(:user) { create(:user, :with_stripe) }

        before do
          sign_in user
          allow(Stripe::Subscription).to receive(:list).and_return(double(data: []))
        end

        it "creates a checkout session and redirects" do
          session_double = double(url: "https://checkout.stripe.com/pay/cs_test_456")
          allow(Stripe::Checkout::Session).to receive(:create).and_return(session_double)

          post subscription_path
          expect(response).to redirect_to("https://checkout.stripe.com/pay/cs_test_456")
          expect(Stripe::Checkout::Session).to have_received(:create)
        end

        it "reuses the Stripe customer instead of sending the email" do
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

          post subscription_path

          expect(Stripe::Checkout::Session).to have_received(:create)
            .with(hash_including(customer: user.stripe_customer_id))
          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_excluding(:customer_email))
        end
      end

      context "when Stripe fails" do
        let(:user) { create(:user) }
        let(:error) { Stripe::InvalidRequestError.new("No such price: 'price_123'", "price") }

        before do
          sign_in user
          allow(Stripe::Checkout::Session).to receive(:create).and_raise(error)
          allow(Sentry).to receive(:capture_exception)
        end

        it "shows a generic message instead of Stripe's, beside the prices" do
          post subscription_path

          expect(flash[:alert]).to eq(I18n.t("subscriptions.checkout_failed"))
          expect(response).to redirect_to(new_subscription_path)
        end

        it "keeps the yearly plan chosen" do
          allow(Stripe::Price).to receive(:list).and_raise(error)
          post subscription_path, params: { billing: "yearly" }
          expect(response).to redirect_to(new_subscription_path(billing: "yearly"))
        end

        it "reports the error to Sentry" do
          post subscription_path

          expect(Sentry).to have_received(:capture_exception).with(error, extra: { user_id: user.id })
        end
      end
    end

    describe "#portal" do
      let(:user) { create(:user, :with_stripe) }
      let(:error) { Stripe::InvalidRequestError.new("No such customer: 'cus_123'", "customer") }

      before do
        sign_in user
        allow(Stripe::BillingPortal::Session).to receive(:create).and_raise(error)
        allow(Sentry).to receive(:capture_exception)
      end

      context "when Stripe fails" do
        it "redirects to the account page with a generic message" do
          post portal_subscription_path
          expect(response).to redirect_to(edit_user_registration_path)
          expect(flash[:alert]).to eq(I18n.t("subscriptions.portal_failed"))
        end

        it "reports the error to Sentry" do
          post portal_subscription_path

          expect(Sentry).to have_received(:capture_exception).with(error, extra: { user_id: user.id })
        end
      end
    end
  end
end
