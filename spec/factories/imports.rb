FactoryBot.define do
  factory :import do
    account

    after(:build) do |import|
      import.file.attach(
        io: StringIO.new("Data,Valor,Identificador,Descrição\n"),
        filename: "extrato.csv",
        content_type: "text/csv"
      )
    end
  end
end
