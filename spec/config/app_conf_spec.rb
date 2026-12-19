require "rails_helper"

RSpec.describe AppConf do
  describe ".default_db_name_test" do
    it "is done_test without DONE_DB_NAME" do
      expect(described_class.default_db_name_test({})).to eq("done_test")
    end

    it "follows DONE_DB_NAME" do
      expect(described_class.default_db_name_test("DONE_DB_NAME" => "done_wt_fix")).to eq("done_wt_fix_test")
    end
  end
end
