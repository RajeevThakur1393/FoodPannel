- [x] Verify that the copilot-instructions.md file in the .github directory is created.
- [x] Clarify Project Requirements: Swiggy-style Node/Express backend with customer, admin, and restaurant portals.
- [x] Scaffold the Project: Node API and Flutter customer/portal apps created; the Flutter app is maintained separately from this deployment repository.
- [x] Customize the Project: Added commerce, coupon, payment, tracking, favourites, address, admin CRUD, and provider management flows.
- [x] Install Required Extensions: No additional extensions required.
- [x] Compile the Project: Backend syntax and the customer/portal website build successfully.
- [x] Create and Run Task: API and website tasks are configured in this repository; Flutter tasks belong to its separate project.
- [x] Launch the Project: API runs on 3000; customer website and partner portal run on 3002.
- [x] Ensure Documentation is Complete: README documents the complete feature set and demo credentials.

Project conventions:
- Backend: `backend/`, run with `npm run dev`.
- Customer website and partner portal: `web_app/`.
- Flutter customer and partner apps: separate `MyCanteenFlutter` project, outside this repository.
- API: `http://localhost:3000/api`.
- Website: port 3002; partner/admin portal at `/admin`.
