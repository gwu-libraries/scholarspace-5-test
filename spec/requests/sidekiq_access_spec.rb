# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Sidekiq access', type: :request do
  include Devise::Test::IntegrationHelpers

  before do
    allow(Sidekiq::Web).to receive(:call).and_return([200, { 'content-type' => 'text/plain' }, ['Sidekiq']])
  end

  def user_with_role(role = nil)
    user = User.create!(
      email: "#{SecureRandom.uuid}@example.edu",
      password: 'Password123!'
    )
    user.roles << Role.find_or_create_by!(name: role) if role
    user
  end

  it 'allows admins to access Sidekiq and its nested routes' do
    sign_in user_with_role('admin')

    ['/sidekiq', '/sidekiq/queues'].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(response.body).to eq('Sidekiq')
    end
  end

  [nil, 'content-admin'].each do |role|
    it "does not allow #{role || 'regular'} users to access Sidekiq" do
      sign_in user_with_role(role)

      get '/sidekiq/queues'

      expect(Sidekiq::Web).not_to have_received(:call)
    end
  end

  it 'does not allow guests to access Sidekiq' do
    get '/sidekiq/queues'

    expect(Sidekiq::Web).not_to have_received(:call)
  end
end
