FactoryBot.define do
  factory :import_format do
    user
    sequence(:name) { |n| "Formato #{n}" }

    trait :csv do
      file_type { "csv" }
      csv_header { "Data,Valor,Descrição" }
      date_column { "Data" }
      amount_column { "Valor" }
      description_column { "Descrição" }
      date_format { "%d/%m/%Y" }
      amount_format { "decimal_point" }
      sign { "as_is" }
    end

    trait :pdf do
      file_type { "pdf" }
      candidate_pattern { '\A\d{2}/\d{2}\s' }
      line_pattern { '\A(?<day>\d{2})/(?<month>\d{2})\s+(?<description>.+?)\s+(?<amount>\d+,\d{2})\z' }
      due_date_pattern { 'Vencimento (?<day>\d{2})/(?<month>\d{2})/(?<year>\d{4})' }
      amount_format { "decimal_comma" }
      sign { "negate" }
    end
  end
end
