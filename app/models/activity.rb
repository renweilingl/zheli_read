class Activity < ApplicationRecord

  def active?
    start_date <= Date.today &&  deatline_date >= Date.today
  end

end
