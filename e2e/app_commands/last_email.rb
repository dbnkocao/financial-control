mail = ActionMailer::Base.deliveries.last

if mail
  { to: mail.to, subject: mail.subject, text: (mail.text_part || mail).body.decoded }
end
