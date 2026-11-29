import datetime
import os
import re
from dotenv import load_dotenv

load_dotenv()

DB_HOST = os.getenv('DB_HOST', '127.0.0.1')
DB_PORT = int(os.getenv('DB_PORT', '3306'))
DB_NAME = os.getenv('DB_NAME', 'accessqr')
DB_USER = os.getenv('DB_USER', 'accessqr_app')
DB_PASSWORD = os.getenv('DB_PASSWORD', '')
JWT_SECRET = os.getenv('JWT_SECRET', '')
JWT_HORAS = 8

DB_TIMEZONE = os.getenv('DB_TIMEZONE', '-05:00')

_horas = int(DB_TIMEZONE[:3])
_minutos = int(DB_TIMEZONE[4:6])
if _horas < 0:
    _minutos = -_minutos
ZONA = datetime.timezone(datetime.timedelta(hours=_horas, minutes=_minutos))

if not re.fullmatch(r'[+-]\d{2}:\d{2}', DB_TIMEZONE):
    raise RuntimeError('DB_TIMEZONE debe tener el formato +HH:MM o -HH:MM')

if not JWT_SECRET:
    raise RuntimeError('Falta JWT_SECRET en el archivo .env')