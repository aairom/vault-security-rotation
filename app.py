"""
Vault Secret Rotation Demo Application
This Flask application demonstrates automatic secret rotation using HashiCorp Vault.
It rotates database credentials daily and displays the current secret information.
"""

import os
import logging
from datetime import datetime, timedelta
from flask import Flask, render_template, jsonify
import hvac
from apscheduler.schedulers.background import BackgroundScheduler
import psycopg2
from psycopg2 import OperationalError

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

app = Flask(__name__)

# Vault configuration
VAULT_ADDR = os.getenv('VAULT_ADDR', 'http://vault:8200')
VAULT_TOKEN = os.getenv('VAULT_TOKEN', 'root')
VAULT_NAMESPACE = os.getenv('VAULT_NAMESPACE', '')
DB_SECRET_PATH = os.getenv('DB_SECRET_PATH', 'database/creds/app-role')

# Application state
current_credentials = {
    'username': None,
    'password': None,
    'last_rotation': None,
    'next_rotation': None,
    'rotation_count': 0
}

vault_client = None


def initialize_vault_client():
    """Initialize the Vault client with authentication."""
    global vault_client
    try:
        vault_client = hvac.Client(
            url=VAULT_ADDR,
            token=VAULT_TOKEN,
            namespace=VAULT_NAMESPACE
        )
        
        if vault_client.is_authenticated():
            logger.info("Successfully authenticated with Vault")
            return True
        else:
            logger.error("Failed to authenticate with Vault")
            return False
    except Exception as e:
        logger.error(f"Error initializing Vault client: {e}")
        return False


def rotate_database_credentials():
    """
    Rotate database credentials by requesting new ones from Vault.
    This simulates the secret rotation process.
    """
    global current_credentials
    
    try:
        logger.info("Starting credential rotation...")
        
        # Read new credentials from Vault
        # In a real scenario, this would generate new dynamic credentials
        response = vault_client.secrets.kv.v2.read_secret_version(
            path='app/database',
            mount_point='secret'
        )
        
        if response and 'data' in response and 'data' in response['data']:
            data = response['data']['data']
            
            # Update current credentials
            old_username = current_credentials['username']
            current_credentials['username'] = data.get('username')
            current_credentials['password'] = data.get('password')
            current_credentials['last_rotation'] = datetime.utcnow().isoformat()
            current_credentials['next_rotation'] = (
                datetime.utcnow() + timedelta(days=1)
            ).isoformat()
            current_credentials['rotation_count'] += 1
            
            logger.info(
                f"Credentials rotated successfully. "
                f"Old user: {old_username}, New user: {current_credentials['username']}"
            )
            
            # In a production environment, you would:
            # 1. Update application database connections
            # 2. Revoke old credentials
            # 3. Test new credentials
            
            return True
        else:
            logger.error("No data received from Vault")
            return False
            
    except Exception as e:
        logger.error(f"Error rotating credentials: {e}")
        return False


def test_database_connection():
    """
    Test database connection with current credentials.
    This is a simulation - adjust for your actual database.
    """
    try:
        # This is a mock test - in production, use actual DB connection
        if current_credentials['username'] and current_credentials['password']:
            logger.info("Database connection test: SUCCESS (simulated)")
            return True
        else:
            logger.warning("Database connection test: FAILED - No credentials")
            return False
    except Exception as e:
        logger.error(f"Database connection test failed: {e}")
        return False


def initialize_secrets():
    """Initialize secrets on application startup."""
    logger.info("Initializing secrets...")
    
    # Create initial secret in Vault if it doesn't exist
    try:
        vault_client.secrets.kv.v2.create_or_update_secret(
            path='app/database',
            secret={
                'username': f'app_user_{datetime.utcnow().strftime("%Y%m%d_%H%M%S")}',
                'password': f'secure_pass_{os.urandom(8).hex()}',
                'host': 'postgres',
                'port': '5432',
                'database': 'appdb'
            },
            mount_point='secret'
        )
        logger.info("Initial secret created in Vault")
    except Exception as e:
        logger.warning(f"Could not create initial secret: {e}")
    
    # Perform initial rotation
    rotate_database_credentials()


@app.route('/')
def index():
    """Main page showing current secret status."""
    return render_template('index.html')


@app.route('/api/status')
def get_status():
    """API endpoint to get current secret rotation status."""
    return jsonify({
        'vault_connected': vault_client.is_authenticated() if vault_client else False,
        'current_user': current_credentials['username'],
        'last_rotation': current_credentials['last_rotation'],
        'next_rotation': current_credentials['next_rotation'],
        'rotation_count': current_credentials['rotation_count'],
        'db_connection_ok': test_database_connection()
    })


@app.route('/api/rotate', methods=['POST'])
def manual_rotate():
    """API endpoint to manually trigger credential rotation."""
    success = rotate_database_credentials()
    return jsonify({
        'success': success,
        'message': 'Rotation completed' if success else 'Rotation failed',
        'current_user': current_credentials['username'],
        'rotation_count': current_credentials['rotation_count']
    })


@app.route('/health')
def health():
    """Health check endpoint for Kubernetes."""
    vault_ok = vault_client.is_authenticated() if vault_client else False
    db_ok = test_database_connection()
    
    if vault_ok and db_ok:
        return jsonify({'status': 'healthy'}), 200
    else:
        return jsonify({
            'status': 'unhealthy',
            'vault': vault_ok,
            'database': db_ok
        }), 503


@app.route('/ready')
def ready():
    """Readiness check endpoint for Kubernetes."""
    if current_credentials['username'] is not None:
        return jsonify({'status': 'ready'}), 200
    else:
        return jsonify({'status': 'not ready'}), 503


def setup_scheduler():
    """Setup the background scheduler for automatic rotation."""
    scheduler = BackgroundScheduler()
    
    # Schedule rotation every 24 hours
    scheduler.add_job(
        func=rotate_database_credentials,
        trigger='interval',
        hours=24,
        id='rotate_credentials',
        name='Rotate database credentials',
        replace_existing=True
    )
    
    # For demo purposes, also schedule every 5 minutes
    scheduler.add_job(
        func=rotate_database_credentials,
        trigger='interval',
        minutes=5,
        id='rotate_credentials_demo',
        name='Rotate credentials (demo - every 5 min)',
        replace_existing=True
    )
    
    scheduler.start()
    logger.info("Scheduler started - credentials will rotate every 24 hours (and every 5 minutes for demo)")


# Initialize application on module load (for gunicorn)
logger.info("Starting Vault Secret Rotation Demo Application")

# Initialize Vault client
if initialize_vault_client():
    # Initialize secrets
    initialize_secrets()
    
    # Setup automatic rotation scheduler
    setup_scheduler()
    logger.info("Application initialized successfully")
else:
    logger.error("Failed to initialize Vault client")

if __name__ == '__main__':
    # Start Flask application directly (for development)
    app.run(host='0.0.0.0', port=5000, debug=False)

# Made with Bob
