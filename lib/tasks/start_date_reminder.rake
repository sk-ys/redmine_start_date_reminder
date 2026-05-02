namespace :start_date_reminder do
  desc "Send start date reminder emails"
  task send_reminders: :environment do
    StartDateReminder.send_reminders
  end
end
