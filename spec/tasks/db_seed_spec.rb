require "rails_helper"

# db/seeds.rb runs in development only, here on the empty test database, in the example's transaction
RSpec.describe "db:seed" do
  def seed = Rails.application.load_seed

  before { allow(AppConf).to receive(:environment).and_return("development") }

  it "seeds both orgs, with a participant, days and entries in each project" do
    expect { seed }.to output(/all done/).to_stdout

    expect(Member.all.map { [ it.user.email, it.org.name, it.role ] })
      .to contain_exactly([ "andy@example.com", "Lyvo", "owner" ], [ "doro@example.com", "Demo", "member" ])
    expect(Project.all.map { [ it.name, it.participants.count, it.days.any? ] })
      .to contain_exactly([ "example project", 1, true ], [ "2026 V1", 1, true ])
  end

  it "has each participant log in their own project only" do
    expect { seed }.to output.to_stdout

    expect(Entry.includes(:member, day: :project).map { [ it.day.project.name, it.member.user.email ] }.uniq)
      .to contain_exactly([ "example project", "doro@example.com" ], [ "2026 V1", "andy@example.com" ])
  end

  it "refuses to run on a database that holds records" do
    create(:org)

    expect { seed }.to raise_error(SystemExit).and output(/Refusing to seed/).to_stderr
  end
end
