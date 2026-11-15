FactoryBot.define do
  factory :import do
    account
    user { account&.user || association(:user) }

    trait :with_new_account do
      account { nil }
      sequence(:new_account_name) { |n| "Banco Novo #{n}" }
    end

    after(:build) do |import|
      import.file.attach(
        io: StringIO.new("Data,Valor,Identificador,Descrição\n"),
        filename: "extrato.csv",
        content_type: "text/csv"
      )
    end
  end
end
