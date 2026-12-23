Notes: add Load indicators when suitable


Bugs:
Hardcoded values everywhere in the UI.
Signing with google is not working.
Fixed Profile updates.
Farm/Fields Inconsistancy.

Set-Location d:\AgriTech\agritech_backend\public
php -d extension=fileinfo -d extension=mbstring -d extension=pdo_sqlite -d extension=sqlite3 -d extension=gd -S 0.0.0.0:8000 ..\vendor\laravel\framework\src\Illuminate\Foundation\resources\server.php