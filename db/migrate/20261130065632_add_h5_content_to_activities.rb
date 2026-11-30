class AddH5ContentToActivities < ActiveRecord::Migration[7.1]
  def change
    add_column :activities, :h5_contents, :json
  end
end
