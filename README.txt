GH GUNG HUI AIR CON PTE LTD — WSH Portal package

Files:
1) index.html — responsive portal (Admin login, add worker, worker PIN login, QR scan/manual worksite ID, GPS capture, clock in/out, attendance report)
2) setup.sql — database additions and secure RPC functions.

IMPORTANT:
- This package is prepared for the existing Supabase project and company IDs from your setup.
- First run setup.sql in Supabase SQL Editor.
- Then replace the repository's index.html with this index.html and commit.
- Existing admin email is mahinzaman086@gmail.com.
- Workers are added from the Admin panel with a 4–6 digit PIN.
- Give each worker their PIN privately.
- QR code content must be the exact Worksite UUID (for ECC NDCS use the selected worksite ID already recorded in your project).
- GPS is captured by the browser. This is a starter implementation, not tamper-proof GPS verification.
- Paid minutes are calculated as elapsed time minus 60 minutes on each completed attendance record. For shifts shorter than one hour, paid minutes become zero.
- Test with one worker before using operationally. Back up existing database first.
- Never put a Supabase service-role key in this website. The publishable key is used here.
