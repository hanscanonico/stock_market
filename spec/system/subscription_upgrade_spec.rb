# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Subscription upgrade" do
  before { driven_by(:rack_test) }

  describe "pricing page" do
    context "when signed in as free user" do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      def plans(rule) = find("tr", text: rule).all("td").map(&:text)

      it "puts the two plans side by side, rule by rule", :aggregate_failures do
        visit new_subscription_path

        expect(plans("Active alerts, on a price or an indicator")).to eq(%w[1 Unlimited])
        expect(plans("Saved searches")).to eq(["1", "Unlimited*"])
        expect(plans("Calls a day from your AI assistants")).to eq(["50", "Unlimited*"])
        expect(plans("An email each time your agents trade")).to eq(["–Not included", "✓Included"])
        expect(page).to have_text("Your current plan").and have_text("In both plans")
        expect(find_by_id("fair_use")).to have_text("30 calls a minute from your assistants, one strategy test at a time, and at most 100 agents and 100 saved searches")
      end

      it "offers Pro at the launch price, beside the regular one", :aggregate_failures do
        visit new_subscription_path

        within(".pricing-plan-pro") do
          expect(page).to have_css("h2", text: "Pro Launch price")
          expect(page).to have_css("s", text: "€9")
          expect(page).to have_text("€5/month")
        end
        expect(page).to have_text("Your price doesn't go up while you stay subscribed.")
      end

      it "leads from each group of rules to the page it speaks of" do
        visit new_subscription_path

        expect(all("table [scope=rowgroup] a").to_h { |link| [link.text, link[:href]] })
          .to eq("Strategy tests, on past prices" => "/alpha-arena/backtests/new", "Stock screener" => "/screeners", "Alerts" => "/stock-alerts",
                 "Alpha Arena, with fake money" => "/alpha-arena", "AI assistants, through MCP" => "/ai-assistants")
      end

      it "leads from an asterisk to its note without Turbo, which would ask for the page again" do
        visit new_subscription_path

        expect(all("a[href='#fair_use']", minimum: 2).pluck("data-turbo").uniq).to eq(["false"])
      end

      it "leaves the site for the payment without Turbo, which can't follow a form there" do
        visit new_subscription_path

        expect(find_button("Subscribe to Pro").ancestor("form")["data-turbo"]).to eq("false")
      end

      it "shows upgrade link in navbar" do
        visit root_path
        expect(page).to have_link("Upgrade to Pro for €5/month", href: new_subscription_path, visible: :all)
      end
    end

    context "with a visitor" do
      it "leads to no page that needs an account" do
        visit new_subscription_path

        all("table [scope=rowgroup] a").map { |link| link[:href] }.each do |path|
          visit path
          expect(page).to have_current_path(path)
        end
      end
    end

    context "when signed in as free user, in a browser" do
      before do
        driven_by(:selenium_chrome_headless)
        accept_cookie_consent
        login_as(create(:user), scope: :user)
        allow(Stripe::Price).to receive(:list).and_return(double(data: [double(id: "price_forty_euros")]))
        allow(Stripe::Checkout::Session).to receive(:create) { |params| double(url: params[:cancel_url]) }
      end

      it "shows the price of the plan chosen, and charges it", :aggregate_failures do
        visit new_subscription_path

        within(".pricing-plan-pro") do
          expect(page).to have_text("Launch price").and have_text("€5/month").and have_no_text("€40/year")
          choose "€40 a year"
          expect(page).to have_text("€40/year").and have_no_text("€5/month").and have_no_text("Launch price")
          click_button "Subscribe to Pro"
        end

        expect(page).to have_text("Checkout cancelled").and have_text("€40/year")
        expect(Stripe::Checkout::Session).to have_received(:create).with(hash_including(line_items: [{ price: "price_forty_euros", quantity: 1 }]))
      end
    end

    context "with a member who read the page to its end" do
      before do
        driven_by(:selenium_chrome_headless)
        accept_cookie_consent
        login_as(create(:user), scope: :user)
        allow(Stripe::Price).to receive(:list).and_return(double(data: [double(id: "price_forty_euros")]))
        allow(Stripe::Checkout::Session).to receive(:create) { |params| double(url: params[:cancel_url]) }
      end

      it "sells there the plan chosen at the top", :aggregate_failures do
        visit new_subscription_path
        button = find(".pricing-end .btn-primary", text: /\ASubscribe to Pro,\s€5 a month\z/)
        expect(page).to have_no_link("Create a free account")
        choose "€40 a year"
        expect(button).to have_text(/\ASubscribe to Pro,\s€40 a year\z/)
        button.click

        expect(page).to have_text("Checkout cancelled")
        expect(Stripe::Checkout::Session).to have_received(:create).with(hash_including(line_items: [{ price: "price_forty_euros", quantity: 1 }]))
      end
    end

    context "with a visitor on a small phone" do
      before do
        driven_by(:selenium_chrome_headless)
        accept_cookie_consent
        emulate_width(320)
      end

      after { clear_emulated_width }

      def cut_cells = page.evaluate_script("[...document.querySelectorAll('table :is(th, td)')].filter((cell) => cell.scrollWidth > cell.clientWidth).length")

      { "/pricing" => "Free Pro", "/fr/pricing" => "Gratuit Pro" }.each do |path, plans|
        it "keeps the plans beside their rules (#{path})", :aggregate_failures do
          visit path

          expect(page).to have_css("thead", text: plans, normalize_ws: true)
          expect(find("thead th:last-child").evaluate_script("this.offsetWidth")).to be > 1
          expect(page_overflow).to eq(0)
          expect(cut_cells).to eq(0)
        end
      end
    end

    context "when signed in as pro user" do
      let(:user) { create(:user, :with_stripe) }

      before { login_as(user, scope: :user) }

      it "shows Pro badge in navbar" do
        visit root_path
        expect(page).to have_css(".badge-warning", text: "Pro", visible: :all)
      end

      it "redirects away from pricing page" do
        visit new_subscription_path
        expect(page).to have_current_path(root_path)
      end

      it "shows billing section on account page" do
        visit edit_user_registration_path
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_active"))
        expect(page).to have_button(I18n.t("devise.registrations.edit.manage_billing"))
      end

      it "does not announce an end date" do
        visit edit_user_registration_path
        sentence_before_date = I18n.t("devise.registrations.edit.subscription_ends", date: "|").split("|").first
        expect(page).to have_no_text(sentence_before_date.strip)
      end
    end

    context "when signed in as a member whose payment was refused" do
      before { login_as(create(:user, :with_stripe, subscription_status: "past_due"), scope: :user) }

      it "leads from any page to what to do about it", :aggregate_failures do
        visit support_path
        click_link "See what to do"

        within("#subscription") do
          expect(page).to have_text("Pro stays active for now. To keep it, open “Manage billing” and pay the invoice")
          expect(page).to have_button("Manage billing")
        end
      end
    end

    context "when signed in as a member who no longer pays" do
      before { login_as(create(:user, :with_stripe, plan: :free, subscription_status: "canceled"), scope: :user) }

      it "still leads to the page of their invoices", :aggregate_failures do
        visit edit_user_registration_path
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_free"))
        expect(page).to have_button(I18n.t("devise.registrations.edit.manage_billing"))
      end
    end

    context "when signed in as a member to whom an admin gave Pro" do
      before { login_as(create(:user, :pro), scope: :user) }

      it "doesn't lead to a billing page that they don't have" do
        visit edit_user_registration_path
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_active"))
        expect(page).to have_no_button(I18n.t("devise.registrations.edit.manage_billing"))
      end
    end

    context "when signed in as a pro user who canceled for the end of the period" do
      let(:user) { create(:user, :with_stripe, subscription_cancel_at: Time.zone.local(2026, 11, 25, 12, 48)) }

      before { login_as(user, scope: :user) }

      it "shows the Pro end date on the account page" do
        visit edit_user_registration_path
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_active"))
        expect(page).to have_text(
          I18n.t("devise.registrations.edit.subscription_ends", date: I18n.l(Date.new(2026, 11, 25), format: :long))
        )
      end

      context "with a French browser" do
        before { page.driver.header("Accept-Language", "fr-FR,fr;q=0.9") }

        it "spells the end date in French" do
          visit edit_user_registration_path
          expect(page).to have_text(
            I18n.t("devise.registrations.edit.subscription_ends", date: "25 novembre 2026", locale: :fr)
          )
        end
      end
    end

    context "when signed in as free user on account page" do
      let(:user) { create(:user) }

      before { login_as(user, scope: :user) }

      it "shows free plan info and upgrade link on account page" do
        visit edit_user_registration_path
        expect(page).to have_text(I18n.t("devise.registrations.edit.subscription_free"))
        expect(page).to have_link("Upgrade to Pro for €5/month", href: new_subscription_path)
        expect(page).to have_no_button(I18n.t("devise.registrations.edit.manage_billing"))
      end
    end
  end
end
