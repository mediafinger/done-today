require "rails_helper"

RSpec.describe "Orgs::RelativeDays" do
  include ActiveSupport::Testing::TimeHelpers

  let(:participant) { create(:participant) }
  let(:org) { participant.org }
  let(:project) { participant.project }
  let(:user) { participant.member.user }

  def nav_link(text) = Nokogiri::HTML(response.body).css("nav a").find { it.text == text }["href"]

  before { sign_in(user) }

  it "redirects yesterday, today and tomorrow to the dated day page" do
    { "yesterday" => Time.zone.yesterday, "today" => Time.zone.today, "tomorrow" => Time.zone.tomorrow }.each do |word, date|
      get relative_day_path(org, project, word)

      expect(response).to redirect_to(day_path(org, project, date))
    end
  end

  it "stays in edit mode" do
    get edit_relative_day_path(org, project, "today")

    expect(response).to redirect_to(edit_day_path(org, project, Time.zone.today))
  end

  # 23:30 UTC: already the 17th in Berlin, still the 16th in Los Angeles
  it "takes the date in the user's time zone" do
    user.update!(time_zone: "America/Los_Angeles")
    travel_to(Time.utc(2026, 10, 16, 23, 30))

    get edit_relative_day_path(org, project, "today")

    expect(response).to redirect_to(edit_day_path(org, project, Date.new(2026, 10, 16)))
  end

  # regression: the nav linked the date of the render, a page left open overnight went to the day before
  it "takes the date of the click, not of the page that links it" do
    travel_to(Time.zone.local(2026, 12, 15, 18, 0))
    get edit_day_path(org, project, Date.new(2026, 12, 15))
    link = nav_link("today")

    travel_to(Time.zone.local(2026, 12, 16, 9, 0))
    get link

    expect(response).to redirect_to(edit_day_path(org, project, Date.new(2026, 12, 16)))
  end

  it "knows no other words" do
    get "/#{org.slug}/#{project.slug}/days/someday"

    expect(response).to have_http_status(:not_found)
  end

  it "is a 404 for a project of someone else" do
    other = create(:project)

    get relative_day_path(other.org, other, "today")

    expect(response).to have_http_status(:not_found)
  end
end
