require "rails_helper"

RSpec.describe "Action Cable configuration" do
  def config_for(environment)
    ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/cable.yml"))[environment]
  end

  it "uses solid_cable in development, writing to the cable database" do
    development = config_for("development")

    expect(development["adapter"]).to eq("solid_cable")
    expect(development.dig("connects_to", "database", "writing")).to eq("cable")
  end

  it "declares the development cable database" do
    databases = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/database.yml"))["development"]

    expect(databases["cable"]).to include("database" => "financial_control_development_cable",
                                          "migrations_paths" => "db/cable_migrate")
  end
end
