const mongoose = require('mongoose');

const addressSchema = new mongoose.Schema({ label: String, line1: String, city: String, pincode: String }, { _id: false });
const userSchema = new mongoose.Schema({ name: String, email: { type: String, unique: true }, password: String, phone: String, status: { type: String, default: 'Active' }, addresses: [addressSchema] });
const menuSchema = new mongoose.Schema({ id: String, name: String, description: String, price: Number, veg: Boolean, image: String, category: String, subcategory: String, available: { type: Boolean, default: true }, rating: { type: Number, default: 4.5 } });
const restaurantSchema = new mongoose.Schema({ id: { type: String, unique: true }, name: String, cuisine: [String], categories: [String], rating: Number, deliveryTime: String, costForTwo: Number, offer: String, image: String, distance: String, isOpen: { type: Boolean, default: true }, menu: [menuSchema] });
const orderSchema = new mongoose.Schema({ id: { type: String, unique: true }, userId: String, restaurantId: String, restaurantName: String, customer: { name: String, phone: String, email: String }, items: Array, address: addressSchema, subtotal: Number, taxRate: Number, taxAmount: Number, platformFee: Number, deliveryFee: Number, couponCode: String, couponDiscount: Number, total: Number, commissionRate: Number, commissionAmount: Number, settlementAmount: Number, paymentMethod: String, paymentStatus: String, status: { type: String, default: 'Placed' }, createdAt: { type: Date, default: Date.now } });

module.exports = {
  User: mongoose.models.User || mongoose.model('User', userSchema),
  Restaurant: mongoose.models.Restaurant || mongoose.model('Restaurant', restaurantSchema),
  Order: mongoose.models.Order || mongoose.model('Order', orderSchema),
};
