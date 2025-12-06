# Panduan Konfigurasi Backend Rails untuk CardioGuardian

## 1. Setup Project Rails

### Instalasi Ruby & Rails
```bash
# Install Ruby 3.2+ (gunakan rbenv atau rvm)
rbenv install 3.2.0
rbenv global 3.2.0

# Install Rails 7.x
gem install rails -v '~> 7.0'

# Buat project baru (API-only)
rails new cardio_api --api --database=postgresql --skip-test
```

### Setup Database
```bash
# Install PostgreSQL (Ubuntu/Debian)
sudo apt-get install postgresql postgresql-contrib

# Buat database user
sudo -u postgres createuser -s cardio_user
sudo -u postgres psql -c "ALTER USER cardio_user PASSWORD 'cardio_pass123';"

# Buat database development & test
createdb cardio_api_development -O cardio_user
createdb cardio_api_test -O cardio_user
```

## 2. Gem Dependencies

Tambahkan ke `Gemfile`:
```ruby
# Authentication
gem 'devise'
gem 'devise-jwt'
gem 'rack-cors'

# QR Code
gem 'rqrcode'

# File upload & processing
gem 'aws-sdk-s3', require: false
gem 'image_processing'

# Background jobs
gem 'sidekiq'
gem 'redis'

# Pagination
gem 'kaminari'

# Serialization
gem 'fast_jsonapi'

# Environment variables
gem 'dotenv-rails'

# UUID support
gem 'pg', '~> 1.1'
```

Install gems:
```bash
bundle install
```

## 3. Konfigurasi Devise & JWT

### Generate Devise
```bash
rails generate devise:install
rails generate devise User
```

### Konfigurasi JWT di `config/initializers/devise.rb`:
```ruby
config.jwt do |jwt|
  jwt.secret = ENV['DEVISE_JWT_SECRET_KEY']
  jwt.dispatch_requests = [
    ['POST', %r{^/api/v1/login$}]
  ]
  jwt.revocation_requests = [
    ['DELETE', %r{^/api/v1/logout$}]
  ]
  jwt.expiration_time = 24.hours.to_i
end
```

### Model User (`app/models/user.rb`):
```ruby
class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable,
         :jwt_authenticatable, jwt_revocation_strategy: self

  has_many :sessions, dependent: :destroy
  has_many :qr_codes, through: :sessions
  
  validates :email, presence: true, uniqueness: true
  validates :name, presence: true
end
```

## 4. Database Migrations

### Generate migrations:
```bash
rails generate migration CreateQrCodes
rails generate migration CreateSessions
rails generate migration CreateUploads
rails generate migration CreateHealthcareProviders
```

### Contoh migration untuk QrCodes:
```ruby
class CreateQrCodes < ActiveRecord::Migration[7.0]
  def change
    create_table :qr_codes, id: :uuid do |t|
      t.string :code, null: false
      t.uuid :healthcare_provider_id
      t.datetime :valid_from
      t.datetime :valid_until
      t.integer :max_duration_minutes, default: 60
      t.boolean :is_used, default: false
      t.timestamps
    end
    
    add_index :qr_codes, :code, unique: true
    add_index :qr_codes, :healthcare_provider_id
  end
end
```

## 5. Controllers API

### Base Controller (`app/controllers/api/v1/base_controller.rb`):
```ruby
class Api::V1::BaseController < ApplicationController
  before_action :authenticate_user!
  
  rescue_from ActiveRecord::RecordNotFound, with: :not_found
  rescue_from StandardError, with: :internal_server_error
  
  private
  
  def not_found(exception)
    render json: { error: 'Resource not found' }, status: :not_found
  end
  
  def internal_server_error(exception)
    Rails.logger.error exception.message
    Rails.logger.error exception.backtrace.join("\n")
    render json: { error: 'Internal server error' }, status: :internal_server_error
  end
end
```

### Auth Controller (`app/controllers/api/v1/auth_controller.rb`):
```ruby
class Api::V1::AuthController < ApplicationController
  skip_before_action :authenticate_user!, only: [:login, :register, :forgot_password]
  
  def login
    user = User.find_for_database_authentication(email: params[:email])
    
    if user&.valid_password?(params[:password])
      token = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil).first
      render json: {
        user: user.as_json(only: [:id, :email, :name]),
        token: token
      }
    else
      render json: { error: 'Invalid credentials' }, status: :unauthorized
    end
  end
  
  def register
    user = User.new(user_params)
    
    if user.save
      token = Warden::JWTAuth::UserEncoder.new.call(user, :user, nil).first
      render json: {
        user: user.as_json(only: [:id, :email, :name]),
        token: token
      }, status: :created
    else
      render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
    end
  end
  
  private
  
  def user_params
    params.require(:user).permit(:email, :password, :password_confirmation, :name, :phone)
  end
end
```

## 6. QR Code Service

### QR Code Generator (`app/services/qr_code_generator.rb`):
```ruby
require 'rqrcode'

class QrCodeGenerator
  def self.generate_code(provider_id, duration_minutes = 60)
    code = SecureRandom.hex(16)
    valid_from = Time.current
    valid_until = valid_from + duration_minutes.minutes
    
    QrCode.create!(
      code: code,
      healthcare_provider_id: provider_id,
      valid_from: valid_from,
      valid_until: valid_until,
      max_duration_minutes: duration_minutes
    )
  end
  
  def self.generate_png(qr_code)
    qrcode = RQRCode::QRCode.new(qr_code.code)
    
    # Generate PNG dengan ukuran 300x300
    qrcode.as_png(
      resize_gte_to: false,
      resize_exactly_to: false,
      fill: 'white',
      color: 'black',
      size: 300,
      border_modules: 4,
      module_px_size: 6,
      file: nil # return data
    )
  end
end
```

## 7. Environment Configuration

Buat file `.env`:
```bash
# Database
DATABASE_URL=postgresql://cardio_user:cardio_pass123@localhost/cardio_api_development

# JWT Secret (generate dengan: rails secret)
DEVISE_JWT_SECRET_KEY=your-super-secret-jwt-key-here

# File Storage (pilih salah satu)
# Local storage
UPLOADS_PATH=./uploads

# AWS S3 (production)
AWS_ACCESS_KEY_ID=your-access-key
AWS_SECRET_ACCESS_KEY=your-secret-key
AWS_BUCKET=your-bucket-name
AWS_REGION=us-east-1

# Redis (untuk Sidekiq)
REDIS_URL=redis://localhost:6379/0

# Rails
RAILS_ENV=development
RAILS_LOG_LEVEL=info
```

## 8. Routes Configuration (`config/routes.rb`):
```ruby
Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      # Authentication
      post 'login', to: 'auth#login'
      post 'register', to: 'auth#register'
      post 'forgot-password', to: 'auth#forgot_password'
      delete 'logout', to: 'auth#logout'
      
      # QR Codes
      resources :qr_codes, only: [:show, :create] do
        member do
          post 'validate'
          get 'png'
        end
      end
      
      # Sessions
      resources :sessions, only: [:index, :show, :create, :update] do
        member do
          post 'start'
          post 'end'
          get 'status'
        end
      end
      
      # Uploads
      resources :uploads, only: [:index, :show, :create] do
        collection do
          post 'init'
          put 'chunk'
          post 'complete'
        end
      end
      
      # User profile
      resource :profile, only: [:show, :update]
    end
  end
end
```

## 9. Background Jobs dengan Sidekiq

### Buat worker untuk upload processing:
```ruby
# app/workers/upload_processor_worker.rb
class UploadProcessorWorker
  include Sidekiq::Worker
  
  def perform(upload_id)
    upload = Upload.find(upload_id)
    UploadProcessor.new(upload).process!
  rescue => e
    Rails.logger.error "Upload processing failed: #{e.message}"
    upload.update!(status: 'failed', error_message: e.message)
  end
end
```

## 10. Testing & Development

### Setup RSpec:
```bash
# Add to Gemfile development group
gem 'rspec-rails'
gem 'factory_bot_rails'
gem 'faker'

bundle install
rails generate rspec:install
```

### Contoh test untuk auth:
```ruby
# spec/requests/api/v1/auth_spec.rb
require 'rails_helper'

RSpec.describe 'Authentication', type: :request do
  describe 'POST /api/v1/login' do
    let(:user) { create(:user, email: 'test@example.com', password: 'password123') }
    
    it 'returns JWT token on successful login' do
      post '/api/v1/login', params: {
        email: 'test@example.com',
        password: 'password123'
      }
      
      expect(response).to have_http_status(:ok)
      expect(json_response).to have_key('token')
      expect(json_response['user']['email']).to eq('test@example.com')
    end
  end
end
```

## 11. Deployment Checklist

### Production setup:
1. **Database**: Setup PostgreSQL dengan backup strategy
2. **Redis**: Untuk Sidekiq job queue
3. **File Storage**: Configure AWS S3 atau MinIO
4. **SSL**: Setup HTTPS dengan Let's Encrypt
5. **Monitoring**: Setup error tracking (Sentry) dan logging
6. **Background Jobs**: Setup Sidekiq dengan systemd atau Docker
7. **Load Balancer**: Nginx atau AWS ELB untuk scaling

### Docker setup (optional):
```dockerfile
# Dockerfile
FROM ruby:3.2-alpine

RUN apk add --no-cache build-base postgresql-dev nodejs yarn

WORKDIR /app
COPY Gemfile* ./
RUN bundle install

COPY . .

EXPOSE 3000
CMD ["bundle", "exec", "rails", "server", "-b", "0.0.0.0"]
```

## 12. Security Best Practices

1. **Environment Variables**: Jangan hardcode credentials
2. **JWT Secret**: Gunakan secret yang kuat dan rotate regularly
3. **Rate Limiting**: Implement rate limiting untuk API endpoints
4. **Input Validation**: Validasi semua user input
5. **File Upload Security**: Scan uploaded files untuk malware
6. **HTTPS Only**: Pastikan semua traffic menggunakan HTTPS
7. **Database Security**: Gunakan connection pooling dan prepared statements

## Next Steps

Setelah setup Rails backend selesai, lanjutkan dengan:
1. Implementasi endpoint API (lihat: PANDUAN_ENDPOINT_API.md)
2. Integrasi chunked upload (lihat: PANDUAN_CHUNKED_UPLOAD.md)
3. Implementasi Flutter frontend dengan autentikasi dan QR scanning