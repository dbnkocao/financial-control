require "rails_helper"

RSpec.describe CategoryAssignment do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let(:category) { create(:category, user: user, name: "Transporte") }
  let(:transaction) { create(:transaction, import: import, account: account, description: "UBER TRIP") }

  def assign(create_rule: false, apply_to_similar: false, pattern: "UBER TRIP")
    described_class.new(user, transaction, category: category, create_rule: create_rule,
                        apply_to_similar: apply_to_similar, pattern: pattern)
  end

  it "categorizes the transaction manually without a rule or a job when both options are off" do
    assignment = assign

    expect { expect(assignment.save).to be(true) }
      .to not_change(CategoryRule, :count).and not_have_enqueued_job(ApplyCategoryToMatchingJob)

    expect(transaction.reload).to have_attributes(category_id: category.id, category_source: "manual")
  end

  it "creates the rule without enqueuing the job when only Criar regra is on" do
    assignment = assign(create_rule: true, pattern: "UBER")

    expect { assignment.save }.to change(CategoryRule, :count).by(1).and not_have_enqueued_job(ApplyCategoryToMatchingJob)

    expect(user.category_rules.last).to have_attributes(pattern: "UBER", category_id: category.id)
    expect(transaction.reload.category_source).to eq("manual")
  end

  it "enqueues the job without creating a rule when only Aplicar is on" do
    assignment = assign(apply_to_similar: true, pattern: "UBER")

    expect { assignment.save }.to not_change(CategoryRule, :count).and have_enqueued_job(ApplyCategoryToMatchingJob).with(user, "UBER", category)
  end

  it "creates the rule and enqueues the job when both options are on" do
    assignment = assign(create_rule: true, apply_to_similar: true, pattern: "UBER")

    expect { assignment.save }.to change(CategoryRule, :count).by(1).and have_enqueued_job(ApplyCategoryToMatchingJob).with(user, "UBER", category)
  end

  it "fails on a duplicate pattern, ignoring case, without categorizing or enqueuing" do
    create(:category_rule, user: user, category: category, pattern: "uber")
    assignment = assign(create_rule: true, apply_to_similar: true, pattern: "UBER")

    expect { expect(assignment.save).to be(false) }
      .to not_change(CategoryRule, :count).and not_have_enqueued_job(ApplyCategoryToMatchingJob)

    expect(assignment.errors).to eq([ "Padrão já está em uso" ])
    expect(transaction.reload).to have_attributes(category_id: nil, category_source: nil)
  end

  [ [ true, false ], [ false, true ], [ true, true ] ].each do |create_rule, apply_to_similar|
    it "fails on a blank pattern (create_rule: #{create_rule}, apply_to_similar: #{apply_to_similar}) without categorizing or enqueuing" do
      assignment = assign(create_rule: create_rule, apply_to_similar: apply_to_similar, pattern: "  ")

      expect { expect(assignment.save).to be(false) }
        .to not_change(CategoryRule, :count).and not_have_enqueued_job(ApplyCategoryToMatchingJob)

      expect(assignment.errors).to eq([ "Padrão não pode ficar em branco" ])
      expect(transaction.reload.category_id).to be_nil
    end
  end

  it "ignores a blank pattern when both options are off" do
    assignment = assign(pattern: "")

    expect(assignment.save).to be(true)
    expect(transaction.reload.category_id).to eq(category.id)
  end
end
