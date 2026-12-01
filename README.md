# WorkNest Coworking Booking System

## Requirements
- Python 3.10+
- MySQL Server
- VS Code (recommended)

## Setup
1. Create a MySQL database by running `schema.sql` in MySQL Workbench.
2. Copy `.env.example` to `.env` and fill in your MySQL password.
3. In a terminal opened in this folder, run:
   - `python -m venv .venv`
   - Windows: `.venv\\Scripts\\activate`
   - `pip install -r requirements.txt`
   - `python app.py`
4. Visit http://127.0.0.1:5000

## Create an admin user
Register an account normally in the website first. Then run this SQL in Workbench, replacing the email:
`UPDATE users SET role='admin' WHERE email='your-email@example.com';`
Log out and log back in to see the Admin menu.

## DBMS project concepts included
- Primary/foreign keys, unique constraints, check constraints, enums
- Many-to-many Room/Amenities relationship
- Joins and group concatenation
- Indexes
- Booking overlap detection
- Revenue and booking reports (additional queries can be run from `queries.sql`)
- CRUD: customer registration, admin room creation, booking, cancellation and status updates

Demo payments are not real transactions.
